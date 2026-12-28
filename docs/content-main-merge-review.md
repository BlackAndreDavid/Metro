# 12 月 20 日内容版与主干试合并

## 结论

远端 `main`（`1a8ca6b`）已包含 `origin/Metro-content`（`4ec32f8`）和 `origin/Metro-art`（`e7bddc3`）。再合一次远端 content 不会带入 12 月 20 日的试玩内容。新版在本地 `codex/metro-1220` 的 `2ba0283`，相对主干有 1 个独有提交。

本次在独立工作树 `codex/merge-check-1220` 以远端主干为基线试合并 `2ba0283`，保留待提交状态。本地 main、原 Metro-content 和新版工作树都未切换或覆盖。原 Metro-content 的车厢场景有本地未提交修改，未混入本次结果。

## 18 个冲突文件

| 数量 | 文件 | 处理结果 |
| --- | --- | --- |
| 4 | `Game/scenes/exploration/authored/` 下的 `street_1.tscn`、`street_siping_road.tscn`、`street_tongji_university.tscn`、`street_wujiaochang.tscn` | 四个场景与新版逐文件一致，保留街区布局、路牌和交互区。通用地库出口继续使用主干的独立交互区与落点。 |
| 1 | `Game/scenes/map/network_page.tscn` | 保留主干高分辨率信息面板，把应急补电和出发按钮放在同一视口，按面板比例调整补电按钮。 |
| 2 | `Game/scripts/cabin_state.gd`、`Game/scripts/home.gd` | 保留四平路开局、带教限制、新闻和补电，接回主干的任务、预加载、存档摘要、地图与界面生命周期。 |
| 3 | `Game/scripts/dialogue/director.gd`、`Game/scripts/ui/pasocol_chat_view.gd`、`Game/scripts/ui/pasocol_desktop.gd` | 两边各写了一套联系人逻辑。合用主干的消息和选项流程，保留新版聊天界面、联系人触发、逐句扣费、失败重发和读档进度。避免重复连接。 |
| 4 | `tools/editors/` 下的 `dialogue.js`、`index.html`、`save_sessions.js`、`server.py` | 保留主干的五个分页、任务、场景登记和复制粘贴。接回双立绘位置、缩放、剧情图和保存。统一撤销重做，兼顾选项、任务与场景修改。 |
| 1 | `test/cases/test_story_dialogue.gd` | 合并两边剧情断言，覆盖角色站位、联系人消息、任务、存档恢复，核对小 A 没有占位立绘。 |
| 3 | `Game/DIALOGUE.md`、`tools/editors/README.md`、`HANDOFF.md` | 合并两边说明及交接历史，更新现行入口与验证结果。 |

## 合并后另外修复

- 地图补电按钮沿信息面板路径查找。测试通过实际视口坐标点击，覆盖带教锁站及应急补电。
- 联系人界面打开期间暂缓任务通知，避免截获点击。恢复任务奖励说明中的药品回收凭证和大额电力，修复技能页返回时视口已卸载的问题。
- 按现有站点、同济商店拾取点、异步预加载和存档行为更新回归用例。编辑器测试兼容首次上传前还没有地图目录的情况。
- 测试器只在一次性副本中预导入主题字体，恢复原工程设置后再做完整导入和运行检查。两个阶段都检查错误日志。游戏主题和用户工程设置未改。

## 验证与边界

- Windows，Godot 4.7.2，隔离存档与离屏 Qt。`test/tools/run_tests.py` 首轮 24/26，通过项包括车厢、带教、对话、新闻、充电、装备与仓库、存档、地图和街区。首轮日志目录为验证副本的 `test/results/20261220T145836Z-bf849dc9/`。
- 两项单独复测。编辑器桥接通过。测试器改用带验证的状态请求确认禁用插件后独立窗口仍可响应，避免将 Windows 虚拟环境启动器的进程号当成窗口进程号。`check_godot_editor_bridge.py` 和 `check_tester.py` 均复测通过，累计 26/26，未再整套重跑。 日志在验证副本的 `godot_editor_bridge-check.txt`、`tester-check.txt` 和 `check-tester/tester/`。
- 额外通过八站连通检查（9 对连接，双向 18 次通行）、街区编辑器新增站点和连接后运行、照明、商品、技能页、任务、联系人及编辑器操作。离屏打开五个剧情分页，验证倍率保存、撤销、重做、角色复制和任务修改。
- `test_state.gd` 是由 `test_menu_flow.gd` 调用的测试集合。单独启动会弹出入口类型错误，正确入口下状态检查 32 项、菜单检查 18 项都通过。
- 限制包括未做完整人工通关或打包验收。连通测试退出时有对象清理警告。主套件外的旧 `test_native_neighborhood.gd` 仍引用旧六站布局和已移除的交互边框，无法独立跑通，未据此恢复撤下的站点。全新目录直接首次打开时仍可能先报主题字体尚未导入，导入完成后复查通过。
