"""Sync the head of a GitHub main push to the Tencent document."""

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib import error, request

from sync import NoRedirect, TencentDocs, format_record, record, token


def associated_pulls(repository, commit):
    opener = request.build_opener(NoRedirect)
    url = f"https://api.github.com/repos/{repository}/commits/{commit}/pulls?per_page=100"
    headers = {
        "Authorization": f"Bearer {os.environ['GH_TOKEN']}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    with opener.open(request.Request(url, headers=headers), timeout=15) as response:
        return json.load(response)


def push_record(event):
    if event["ref"] != "refs/heads/main" or event.get("deleted"):
        return None
    repository = event["repository"]["full_name"]
    commit = event["after"]
    valid_repo = re.fullmatch(r"[\w.-]+/[\w.-]+", repository, re.ASCII)
    if not valid_repo or not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("GitHub 主干更新包含无效的仓库名或提交号。")

    # GitHub reports the merge commit, squash commit, or final rebased commit here.
    for pull in associated_pulls(repository, commit):
        if (pull["merge_commit_sha"] == commit and pull["merged_at"]
                and pull["base"]["ref"] == "main"
                and pull["base"]["repo"]["full_name"].lower() == repository.lower()):
            return format_record(pull["title"], pull["merged_at"], pull["body"] or "")
    return record(commit)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", action="store_true", help="print Markdown without writing to Tencent Docs")
    args = parser.parse_args()
    try:
        if os.environ["GITHUB_EVENT_NAME"] != "push":
            raise ValueError("此命令仅处理 GitHub push 事件。")
        event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text(encoding="utf-8"))
        entry = push_record(event)
        if entry is not None:
            heading, markdown = entry
            if args.preview:
                print(markdown)
            else:
                TencentDocs(token()).append("main", heading, markdown)
                print("已确认 main 章节中的同步记录。")
    except error.HTTPError as exc:
        print(f"查询 GitHub PR 失败（HTTP {exc.code}）。", file=sys.stderr)
        return 1
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.CalledProcessError) as exc:
        print(f"Metro GitHub 同步：{exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
