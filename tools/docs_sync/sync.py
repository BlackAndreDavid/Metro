"""Append Git commit messages to the Metro Tencent document."""

import argparse
import base64
from contextlib import closing, contextmanager
from datetime import datetime, timedelta, timezone
import json
import os
from pathlib import Path
import re
import shlex
import sqlite3
import string
import subprocess
import sys
from urllib import error, request


FILE_URL = "https://docs.qq.com/doc/DZExYZkNLUU5Gck9O"
ENDPOINT = "https://docs.qq.com/api/v6/doc/mcp"
BRANCH_SECTIONS = {
    "main": "main",
    "Metro-function": "-function",
    "Metro-art": "-art",
    "Metro-content": "-content",
}
BRANCH_SECTION_ORDER = tuple(BRANCH_SECTIONS.values())
HOOK_MARKER = "# Metro Tencent Docs post-commit hook"
BEIJING = timezone(timedelta(hours=8))


def git(*args):
    result = subprocess.run(["git", *args], check=True, stdout=subprocess.PIPE)
    return result.stdout.decode("utf-8")


def git_path(name):
    return Path(git("rev-parse", "--path-format=absolute", "--git-path", name).strip())


def revision(ref):
    return git("rev-parse", "--verify", "--end-of-options", f"{ref}^{{commit}}").strip()


def plain_markdown(text):
    return re.sub(f"[{re.escape(string.punctuation)}]", lambda match: "\\" + match[0], text)


def current_branch():
    result = subprocess.run(["git", "symbolic-ref", "--quiet", "--short", "HEAD"],
                            stdout=subprocess.PIPE, check=False)
    if result.returncode not in (0, 1):
        result.check_returncode()
    return result.stdout.decode("utf-8").strip() or "游离 HEAD"


def record(commit):
    timestamp, summary, description = git(
        "show", "-s", "--format=%cI%x00%s%x00%b", commit
    ).split("\0", 2)
    return format_record(summary, timestamp, description)


def format_record(summary, timestamp, description):
    summary = " ".join(summary.splitlines()).strip()
    timestamp = datetime.fromisoformat(timestamp).astimezone(BEIJING).strftime("%Y-%m-%d %H:%M")
    heading = f"{summary} · {timestamp}" if summary else timestamp
    description = description.replace("\r\n", "\n").replace("\r", "\n")
    paragraphs = re.split(r"\n[ \t]*\n+", description.strip())
    body = "\n\n".join("  \n".join(plain_markdown(line.rstrip()) for line in paragraph.splitlines())
                       for paragraph in paragraphs if paragraph)
    markdown = f"\n\n## {plain_markdown(heading)}\n\n"
    return heading, markdown + (f"{body}\n\n" if body else "")


class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


class TencentDocs:
    def __init__(self, token):
        self.headers = {
            "Authorization": token, "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
        }
        self.opener = request.build_opener(NoRedirect)
        self.message_id = 0
        result = self.rpc("initialize", {
            "protocolVersion": "2025-03-26", "capabilities": {},
            "clientInfo": {"name": "metro-docs-sync", "version": "1.0"},
        })
        self.headers["MCP-Protocol-Version"] = result["protocolVersion"]
        self.rpc("notifications/initialized", {}, notification=True)

    def rpc(self, method, parameters, notification=False):
        message = {"jsonrpc": "2.0", "method": method, "params": parameters}
        if not notification:
            self.message_id += 1
            message["id"] = self.message_id
        payload = json.dumps(message, ensure_ascii=False).encode("utf-8")
        try:
            with self.opener.open(request.Request(ENDPOINT, payload, self.headers), timeout=8) as response:
                session = response.headers.get("Mcp-Session-Id")
                if session:
                    self.headers["Mcp-Session-Id"] = session
                if notification:
                    return None
                reply = self.read_reply(response)
        except error.HTTPError as exc:
            raise RuntimeError(f"腾讯文档返回 HTTP {exc.code}，请检查授权和文档权限。") from None
        if "error" in reply or reply.get("id") != self.message_id:
            raise RuntimeError(f"腾讯文档 MCP 调用失败（{method}）。")
        return reply["result"]

    def read_reply(self, response):
        if response.headers.get_content_type() != "text/event-stream":
            return json.load(response)
        data = []
        for raw in response:
            line = raw.decode("utf-8").rstrip("\r\n")
            if line.startswith("data:"):
                data.append(line[5:].lstrip())
            elif not line and data:
                reply = json.loads("\n".join(data))
                if reply.get("id") == self.message_id:
                    return reply
                data.clear()
        raise RuntimeError("腾讯文档未返回 MCP 请求结果。")

    def call(self, name, **args):
        result = self.rpc("tools/call", {"name": name, "arguments": {"file_url": FILE_URL, **args}})
        if result.get("isError"):
            raise RuntimeError(f"腾讯文档拒绝了 {name}，请检查 Token、文档类型和编辑权限。")
        data = result.get("structuredContent")
        if data is None:
            blocks = [block["text"] for block in result.get("content", []) if block["type"] == "text"]
            data = json.loads("\n".join(blocks))
        if data.get("err_msg"):
            raise RuntimeError(f"腾讯文档未完成 {name}。")
        return data

    def ending(self):
        data = self.call("get_last_operable_pos")
        position, version = data.get("position"), data.get("version")
        if type(position) is not int or position < 0 or type(version) is not int or version < 0:
            raise RuntimeError("腾讯文档未返回有效的正文末尾或版本号。")
        return position, version, data.get("preceding_text", "")

    def end(self):
        position, version, _ = self.ending()
        return position, version

    def contains_text(self, text, version):
        version_info = {"base_version": version, "is_latest": False}
        found = self.call("find", text=text, version_info=version_info)
        locations = found.get("text_and_locations", [])
        if not isinstance(locations, list) or not (locations or "read_result" in found or "text_and_locations" in found):
            raise RuntimeError("腾讯文档未返回有效的提交查重结果。")
        return bool(locations)

    def branch_section(self, branch):
        end, version, preceding = self.ending()
        outline = self.call("get_outline", version_info={"base_version": version, "is_latest": False})
        if outline.get("version") != version:
            raise RuntimeError("腾讯文档大纲版本不一致，请重试。")
        sections = [item for item in outline.get("outlines", []) if item.get("level") == "HEADING_LEVEL_1"]
        titles = [item["title"].strip() for item in sections]
        branch_titles = tuple(title for title in titles if title in BRANCH_SECTION_ORDER)
        if branch_titles != BRANCH_SECTION_ORDER:
            raise RuntimeError("腾讯文档的四个分支一级大纲缺失、重复或顺序异常。")
        index = titles.index(BRANCH_SECTIONS[branch])
        if index + 1 < len(sections):
            position = sections[index + 1]["title_start"]
        else:
            if not preceding.endswith("[换行]"):
                raise RuntimeError("最后一个分支需要保留文档末尾的空正文段落。")
            position = end
        if type(position) is not int or not sections[index]["title_end"] <= position <= end:
            raise RuntimeError("腾讯文档未返回有效的分支章节位置。")
        children = {item["title"].strip() for item in sections[index].get("children", [])
                    if item.get("level") == "HEADING_LEVEL_2"}
        return position, version, children

    def append(self, branch, heading, markdown, legacy_marker=None):
        position, version, children = self.branch_section(branch)
        if legacy_marker and self.contains_text(legacy_marker, version):
            return
        # An older retry can encounter a record written before the title format changed.
        if heading in children or f"[{branch}] {heading}" in children:
            return
        self.call("insert_paragraph", idx=position,
                  version_info={"base_version": version, "is_latest": False})
        after, blank_version, _ = self.branch_section(branch)
        if after != position + 1 or blank_version <= version:
            raise RuntimeError("腾讯文档未确认在分支章节内建立独立段落。")
        self.call("insert_markdown", idx=position,
                  version_info={"base_version": blank_version, "is_latest": False},
                  base64_markdown=base64.b64encode(markdown.encode()).decode("ascii"))
        _, _, written = self.branch_section(branch)
        if heading not in written:
            raise RuntimeError("腾讯文档未确认提交已写入对应分支的二级大纲。")


def token():
    value = os.environ.get("TENCENT_DOCS_TOKEN")
    if not value and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as key:
                value, _ = winreg.QueryValueEx(key, "TENCENT_DOCS_TOKEN")
        except FileNotFoundError:
            pass
    if not value or not value.strip():
        raise RuntimeError("请配置 TENCENT_DOCS_TOKEN。")
    return value.strip()


@contextmanager
def queue():
    with closing(sqlite3.connect(git_path("metro-docs-sync.sqlite3"), timeout=2)) as db, db:
        db.execute("CREATE TABLE IF NOT EXISTS pending (sha TEXT PRIMARY KEY, markdown TEXT NOT NULL, branch TEXT)")
        if not any(column[1] == "branch" for column in db.execute("PRAGMA table_info(pending)")):
            db.execute("ALTER TABLE pending ADD COLUMN branch TEXT")
        yield db


def flush():
    # Keep network calls outside the queue database's write lock. A concurrent
    # commit can still enqueue a record while this delivery is in progress.
    with closing(sqlite3.connect(git_path("metro-docs-sync-lock.sqlite3"), timeout=2)) as lock, queue() as db:
        lock.execute("BEGIN EXCLUSIVE")
        client = None
        while True:
            row = db.execute(
                "SELECT sha, markdown, branch FROM pending WHERE branch IN (?, ?, ?, ?) ORDER BY rowid LIMIT 1",
                tuple(BRANCH_SECTIONS),
            ).fetchone()
            if row is None:
                break
            commit, queued_markdown, branch = row
            heading, markdown = record(commit)
            legacy_marker = f"Metro commit {commit}" if queued_markdown.startswith("\n\n## Metro 提交 ") else None
            if client is None:
                client = TencentDocs(token())
            client.append(branch, heading, markdown, legacy_marker)
            db.execute("DELETE FROM pending WHERE sha = ?", (commit,))
            db.commit()
            print(f"已同步 {commit[:12]}。")


def install():
    if Path.cwd().resolve() != Path(__file__).resolve().parents[2]:
        raise RuntimeError("请从仓库根目录运行安装命令。")
    configured = subprocess.run(["git", "config", "--get", "core.hooksPath"], capture_output=True)
    if configured.returncode == 0:
        raise RuntimeError("仓库已配置 core.hooksPath，请先将同步命令接入现有 post-commit。")
    hook = git_path("hooks/post-commit")
    if hook.exists() and HOOK_MARKER not in hook.read_text(encoding="utf-8"):
        raise RuntimeError("已有 post-commit，请把同步命令接入现有钩子。")
    hook.parent.mkdir(parents=True, exist_ok=True)
    python = shlex.quote(Path(sys.executable).as_posix())
    hook.write_bytes(f"#!/bin/sh\n{HOOK_MARKER}\nexec {python} -X utf8 tools/docs_sync/sync.py hook\n".encode("utf-8"))
    hook.chmod(0o755)
    print("已安装 Metro post-commit。")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("install", "hook", "preview", "status", "check", "flush"))
    parser.add_argument("commit", nargs="?", default="HEAD")
    parser.add_argument("--branch", help="select the branch section when previewing a commit")
    args = parser.parse_args()
    try:
        if args.action == "install":
            install()
        elif args.action == "preview":
            commit = revision(args.commit)
            branch = args.branch or current_branch()
            print(record(commit)[1] if branch in BRANCH_SECTIONS else "该分支未配置腾讯文档同步。")
        elif args.action == "status":
            with queue() as db:
                for (sha,) in db.execute("SELECT sha FROM pending ORDER BY rowid"):
                    print(sha)
        elif args.action == "check":
            TencentDocs(token()).branch_section("Metro-content")
            print("可读取目标文档，四个分支章节已核对。")
        elif args.action == "flush":
            flush()
        else:
            commit = revision("HEAD")
            branch = current_branch()
            if branch in BRANCH_SECTIONS:
                _, markdown = record(commit)
                with queue() as db:
                    db.execute("INSERT OR IGNORE INTO pending (sha, markdown, branch) VALUES (?, ?, ?)",
                               (commit, markdown, branch))
            flush()
    except (OSError, ValueError, KeyError, RuntimeError, sqlite3.Error, subprocess.CalledProcessError) as exc:
        print(f"Metro 腾讯文档同步：{exc}", file=sys.stderr)
        return 0 if args.action == "hook" else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
