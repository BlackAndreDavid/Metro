# 提交后同步腾讯文档

## GitHub Desktop 和本地 Git

在装有 Python 3 和 Git 的电脑上，于 Metro 仓库根目录执行：

```powershell
python tools/docs_sync/sync.py install
```

打开[腾讯文档授权页](https://docs.qq.com/open/auth/mcp.html)，用对[目标文档](https://docs.qq.com/doc/DZExYZkNLUU5Gck9O)有编辑权限的账号获取个人 Token。在 Windows 的「编辑账户的环境变量」中添加用户变量 `TENCENT_DOCS_TOKEN`，值为原始 Token。脚本会读取当前进程变量或 Windows 用户变量。Token 请留在本机。 [腾讯文档 MCP 授权说明](https://developer.cloud.tencent.com/mcp/server/11803)

```powershell
python tools/docs_sync/sync.py check
```

`check` 只读验证目标文档的一级大纲。之后从 GitHub Desktop 提交即可触发，无需先推送。终端运行 `git commit` 时走同一个本地 `post-commit`。钩子仅安装在当前仓库；已有自定义钩子时可在其末尾调用 `python tools/docs_sync/sync.py hook`。 [GitHub Desktop 的钩子说明](https://docs.github.com/en/desktop/making-changes-in-a-branch/working-with-git-hooks-in-github-desktop)

原有正文放在一级大纲「待办」。在下列四个分支上本地提交时，脚本根据提交时的分支，在对应一级大纲末尾追加二级标题。标题显示 GitHub Desktop 的 Summary 和北京时间（精确到分钟）。Description 放在二级标题下，留空会省略。纯代码提交也同步提交说明。补发沿用提交当时的分支。

| Git 分支 | 腾讯文档一级标题 |
| --- | --- |
| `main` | main |
| `Metro-function` | -function |
| `Metro-art` | -art |
| `Metro-content` | -content |

其他分支的提交不自动同步。请保留上述四个分支一级标题及其顺序且不要重复；文档中可保留其他一级标题（如「策划内容」「待办」）。若最后一个分支位于文档末尾，请保留文档末尾的空正文段落供追加记录。

```markdown
# -function

## 更新探索交接说明 · 2026-12-12 14:35

补充邮电新村出站和撤离的测试结果。
```

同步失败时，Git 提交照常保留，记录留在本地 Git 目录。下一次提交会尝试补发，也可以手动处理：

```powershell
python tools/docs_sync/sync.py preview HEAD
python tools/docs_sync/sync.py status
python tools/docs_sync/sync.py flush
```

`preview` 查看将追加的标题、时间和说明。预览历史提交时可用 `--branch Metro-art` 指定归档分支。`status` 列出待发提交。`flush` 重试队列。队列以提交号区分，发送前查找对应分支下的同名二级标题。

## GitHub 网页提交与合并

将 [同步工作流](../../.github/workflows/sync-tencent-docs.yml) 和 `tools/docs_sync/` 合入 `main` 即可启用触发器。先在 GitHub 仓库的 **Settings → Secrets and variables → Actions → New repository secret** 添加 `TENCENT_DOCS_TOKEN`，值为有目标文档编辑权限的腾讯文档 Token。GitHub API 查询使用 Actions 自动提供的 `GITHUB_TOKEN`。

- 网页直接提交到 `main` 时，归档最新提交的标题、提交时间和提交说明。
- 网页合并 PR 到 `main` 时，归档 PR 标题、合并时间和 PR 说明。支持 Merge、Squash 和 Rebase。同一次合并只归档一条。
- 记录写入「main」一级大纲，二级标题为「标题 · YYYY-MM-DD HH:mm」，时间为北京时间，说明置于标题下。空说明会省略。

工作流只监听 `main` 的更新，每次推送处理该次更新后的分支头。如果从命令行一次推送多条提交，只处理最后一条。网页提交和合并无需在本机运行钩子。

若日志提示缺少 `TENCENT_DOCS_TOKEN`，请在目标仓库的 **Repository secrets** 添加或更新同名 Secret。本机 Windows 环境变量和 GitHub Repository variables 都不会传给使用 `secrets.TENCENT_DOCS_TOKEN` 的任务。可在原失败运行中选择 **Re-run failed jobs** 补发原先的提交或合并记录。

发送前按「main」内的二级标题查重。相同标题在同一分钟内只保留一条。重跑时会读取 PR 的当前标题和说明，若修改了已同步 PR 的标题，再重跑可能产生新条目。

本地运行下列命令可用模拟事件验证归档，无需 GitHub 或腾讯文档凭据。

```powershell
python -X utf8 test/tools/check_docs_sync.py -v
```
