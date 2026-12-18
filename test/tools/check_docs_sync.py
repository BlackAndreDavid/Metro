"""Exercise the GitHub Actions sync locally without writing the shared document."""

import base64
import io
import json
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "docs_sync"))
import github_sync
import sync


class WebSyncTests(unittest.TestCase):
    def setUp(self):
        self.sha = "a" * 40
        self.repo = "BlackAndreDavid/Metro"
        self.event = {
            "ref": "refs/heads/main", "after": self.sha,
            "repository": {"full_name": self.repo},
        }
        self.pull = {
            "merge_commit_sha": self.sha, "merged_at": "2026-12-12T18:30:20Z",
            "base": {"ref": "main", "repo": {"full_name": self.repo}},
            "title": "更新探索", "body": "整理碰撞。\r\n\r\n# 测试结果",
        }

    def test_direct_commit_and_unrelated_prs(self):
        pulls = [
            {**self.pull, "merge_commit_sha": "b" * 40},
            {**self.pull, "merged_at": None},
            {**self.pull, "base": {"ref": "Metro-function", "repo": {"full_name": self.repo}}},
            {**self.pull, "base": {"ref": "main", "repo": {"full_name": "other/Metro"}}},
        ]
        with patch.object(github_sync, "associated_pulls", return_value=pulls) as lookup, \
                patch.object(sync, "git", return_value="2026-12-12T18:30:20Z\0更新交接\0补充说明。\n"):
            heading, markdown = github_sync.push_record(self.event)
        lookup.assert_called_once_with(self.repo, self.sha)
        self.assertEqual(heading, "更新交接 · 2026-12-13 02:30")
        self.assertIn("补充说明。", markdown)

    def test_merge_writes_one_entry_and_rerun_skips_it(self):
        with TemporaryDirectory() as tmp:
            event_path = Path(tmp) / "event.json"
            client = sync.TencentDocs.__new__(sync.TencentDocs)
            heading = "更新探索 · 2026-12-13 02:30"
            for method, shas in (
                ("merge", ["b" * 40, self.sha]),
                ("squash", [self.sha]),
                ("rebase", ["c" * 40, "d" * 40, self.sha]),
            ):
                with self.subTest(method=method):
                    event = {**self.event, "commits": [{"id": sha} for sha in shas]}
                    event_path.write_text(json.dumps(event), encoding="utf-8")
                    with patch.dict(os.environ, {"GITHUB_EVENT_NAME": "push", "GITHUB_EVENT_PATH": str(event_path)}), \
                            patch.object(sys, "argv", ["github_sync.py"]), patch("sys.stdout", new_callable=io.StringIO), \
                            patch.object(github_sync, "associated_pulls", return_value=[self.pull]), \
                            patch.object(github_sync, "token", return_value="test"), \
                            patch.object(github_sync, "TencentDocs", return_value=client), \
                            patch.object(client, "branch_section", side_effect=[
                                (1, 2, set()), (2, 3, set()), (20, 4, {heading}), (20, 4, {heading}),
                            ]) as section, patch.object(client, "call") as write:
                        self.assertEqual(github_sync.main(), 0)
                        self.assertEqual(github_sync.main(), 0)
                    self.assertEqual([call.args for call in section.call_args_list], [("main",)] * 4)
                    self.assertEqual([call.args[0] for call in write.call_args_list],
                                     ["insert_paragraph", "insert_markdown"])
                    markdown = base64.b64decode(write.call_args.kwargs["base64_markdown"]).decode()
                    self.assertEqual(markdown,
                                     "\n\n## 更新探索 · 2026\\-12\\-13 02\\:30\n\n整理碰撞。\n\n\\# 测试结果\n\n")

    def test_ignores_non_main_and_deleted_events(self):
        with patch.object(github_sync, "associated_pulls") as lookup:
            self.assertIsNone(github_sync.push_record({**self.event, "ref": "refs/heads/Metro-art"}))
            self.assertIsNone(github_sync.push_record({**self.event, "deleted": True}))
        lookup.assert_not_called()


class OutlineValidationTests(unittest.TestCase):
    def make_client(self, titles, end=200, preceding="[换行]-content[换行]", children=None):
        client = sync.TencentDocs.__new__(sync.TencentDocs)
        outlines = []
        cursor = 0
        for title in titles:
            outlines.append({
                "level": "HEADING_LEVEL_1",
                "title": f"{title}\r",
                "title_start": cursor,
                "title_end": cursor + 10,
                "children": (children or {}).get(title, []),
            })
            cursor += 20
        client.ending = lambda: (end, 7, preceding)
        client.call = lambda name, **kwargs: {"version": 7, "outlines": outlines}
        return client

    def test_allows_extra_non_branch_h1_headings(self):
        client = self.make_client(
            ["策划内容", "待办", "main", "-function", "-art", "-content"],
            children={"main": [{"level": "HEADING_LEVEL_2", "title": "旧记录 · 2026-12-12 10:00"}]},
        )
        position, version, children = client.branch_section("main")
        self.assertEqual((position, version), (60, 7))
        self.assertEqual(children, {"旧记录 · 2026-12-12 10:00"})

        content_pos, content_ver, _ = client.branch_section("Metro-content")
        self.assertEqual((content_pos, content_ver), (200, 7))

    def test_extra_h1_after_last_branch_does_not_require_trailing_blank_line(self):
        client = self.make_client(
            ["策划内容", "待办", "main", "-function", "-art", "-content", "归档"],
            preceding="正文末尾",
        )
        position, version, _ = client.branch_section("Metro-content")
        self.assertEqual((position, version), (120, 7))

    def test_rejects_missing_duplicate_or_reordered_branch_headings(self):
        invalid_outlines = [
            ["策划内容", "待办", "main", "-function", "-art"],
            ["策划内容", "待办", "main", "main", "-function", "-art", "-content"],
            ["策划内容", "待办", "main", "-art", "-function", "-content"],
        ]
        for titles in invalid_outlines:
            with self.subTest(titles=titles):
                client = self.make_client(titles)
                with self.assertRaises(RuntimeError):
                    client.branch_section("Metro-content")

    def test_requires_trailing_blank_paragraph_when_branch_is_last_h1(self):
        client = self.make_client(
            ["策划内容", "待办", "main", "-function", "-art", "-content"],
            preceding="-content",
        )
        with self.assertRaises(RuntimeError):
            client.branch_section("Metro-content")


if __name__ == "__main__":
    unittest.main()
