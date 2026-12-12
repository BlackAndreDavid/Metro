# 提交后同步腾讯文档

在装有 Python 3 和 Git 的电脑上，于 Metro 仓库根目录执行：

```powershell
python tools/docs_sync/sync.py install
```

打开[腾讯文档授权页](https://docs.qq.com/open/auth/mcp.html)，用对[目标文档](https://docs.qq.com/doc/DZExYZkNLUU5Gck9O)有编辑权限的账号获取个人 Token。在 Windows 的「编辑账户的环境变量」中添加用户变量 `TENCENT_DOCS_TOKEN`，值为原始 Token。脚本会读取当前进程变量或 Windows 用户变量。Token 请留在本机。 [腾讯文档 MCP 授权说明](https://developer.cloud.tencent.com/mcp/server/11803)

```powershell
python tools/docs_sync/sync.py check
```

`check` 只读验证目标文档的一级大纲。之后从 GitHub Desktop 提交即可触发，无需先推送。终端运行 `git commit` 时走同一个本地 `post-commit`。钩子仅安装在当前仓库；已有自定义钩子时可在其末尾调用 `python tools/docs_sync/sync.py hook`。 [GitHub Desktop 的钩子说明](https://docs.github.com/en/desktop/making-changes-in-a-branch/working-with-git-hooks-in-github-desktop)

原有正文放在一级大纲「待办」。在下列四个分支上本地提交时，脚本根据提交时的分支，在对应一级大纲末尾追加二级标题。标题显示当前分支、GitHub Desktop 的 Summary 和北京时间（精确到分钟）。Description 放在二级标题下，留空会省略。纯代码提交也同步提交说明。补发沿用提交当时的分支。

| Git 分支 | 腾讯文档一级标题 |
| --- | --- |
| `main` | main |
| `Metro-function` | -function |
| `Metro-art` | -art |
| `Metro-content` | -content |

其他分支的提交不自动同步。请保留五个一级标题及其顺序，并保留文档末尾的空正文段落，供最后一个分支追加记录。

```markdown
# -function

## [Metro-function] 更新探索交接说明 · 2026-12-12 14:35

补充邮电新村出站和撤离的测试结果。
```

同步失败时，Git 提交照常保留，记录留在本地 Git 目录。下一次提交会尝试补发，也可以手动处理：

```powershell
python tools/docs_sync/sync.py preview HEAD
python tools/docs_sync/sync.py status
python tools/docs_sync/sync.py flush
```

`preview` 查看将追加的分支、标题、时间和说明。预览历史提交时可用 `--branch Metro-art` 指定分支标签。`status` 列出待发提交。`flush` 重试队列。队列以提交号区分，发送前查找对应分支下的同名二级标题。GitHub 网页上的提交不会在本机触发该钩子。
