# 终末地铁开发手册

**从这里接手**　[最近一次改动](../HANDOFF.md) · [跑游戏](../Game/README.md) · [改内容](../tools/editors/README.md) · [跑测试](../test/README.md) · [跨项目规范](project-standard/README.md)

这份手册描述当前合并工作区的实现。分支、未提交内容和验收结果随开发变化，查交接记录和自己的 Git 状态。旧记录用于追溯决策。当前代码和需求对不上时，列出差异再处理。

## 1　先认准工程

以同时包含 `Game/project.godot`、`tools/`、`test/` 的 Git 仓库为根。Godot 4.7.2 打开 [Game/project.godot](../Game/project.godot)，按 F5，从主菜单进入存档。`res://` 对应 `Game/`。不要在早期 Demo、导出副本或另一个工作树里改正式玩法。

从候选仓库目录执行下列只读检查。外层目录也可能是 Git 仓库，仅看到分支名不足以确认工程。

```powershell
git rev-parse --show-toplevel
git worktree list
git status -sb
git branch -vv
git log -1 --oneline
git rev-parse -q --verify MERGE_HEAD
git diff --stat
git diff --cached --stat
git ls-files -u
```

`MERGE_HEAD` 有输出时，先看正在合并的双方与暂存区。冲突列表为空只表示索引没有待解决项。已有合并未完成时保留现场，不切分支、不重开合并。`origin/main` 代表本地记录的远端位置，确认最新线上状态需另行同步。

## 2　从一次游戏看模块关系

```mermaid
flowchart TD
    M[主菜单] --> S[选档或建档]
    S --> G[GameSession 交接选中的状态]
    G --> H[Home 车厢与页面调度]
    H <--> D[电脑与线路图]
    H <--> T[交易与储物]
    H --> P[整备与选择背包]
    P --> E[已登记站口的地表探索]
    E -->|撤离或超时| H
    H -->|休息结算| F[下一日存档与摘要]
    H <-->|读取与调用规则| C[CabinState 当前局]
    C -->|剧情和任务事件| Q[剧情导演与任务系统]
    Q --> V[立绘、随行字幕、通讯与提示]
```

这是单个 Godot 工程。**Home 管页面和流程，CabinState 持有当前局，编辑器写入游戏实际读取的文件。** UI 可保留拖拽预览、选中项和临时托盘。钱、物品归属和任务完成条件以共享状态为准。目录按现状组织，新增需求沿已有入口接入。

| 要找什么 | 从这里开始 | 关键边界 |
| --- | --- | --- |
| 选档与读档 | [选档](../Game/scripts/ui/save_select.gd) → [GameSession](../Game/scripts/core/game_session.gd) → [Home](../Game/scripts/home.gd) | `select_slot` 选择，`take_selected_state` 交给 Home。直接运行子场景会绕开菜单初始化 |
| 车厢、页面与热点 | [Home](../Game/scripts/home.gd) 的 `use_hotspot`、`begin_page`，以及 [单节车厢](../Game/scripts/ui/authored_cabin.gd) | 走车门用 `use_hotspot("gear")`，它会初始化出发配置。单节正式整备与多节兼容页分开 |
| 经济、库存与探索结算 | [CabinState](../Game/scripts/cabin_state.gd) → [储物算法](../Game/scripts/storage/storage_component.gd)、[装备规则](../Game/scripts/items/equipment_rules.gd) | 交易走预览和提交，物品拖放走候选占位、校验和落位。失败后不扣款、不丢物 |
| 出站与撤离 | [正式街区登记](../Game/scenes/exploration/authored/street_district.tres) → [探索场景](../Game/scenes/exploration/authored/exploration.tscn) → [街景控制](../Game/scripts/exploration/authored_surface.gd) | `confirm_departure` 校验站口并调用 `depart`。正常撤离走 `extract_at`，超时走 `fail_trip`，都要检查回车后的状态 |
| 演出与进度 | [剧情导演](../Game/scripts/dialogue/director.gd)、[对话视图](../Game/scripts/ui/dialogue_view.gd)、[任务系统](../Game/scripts/core/quest_system.gd) | 导演按事件与条件选段。任务读取状态，Home 监听进度变化。不能靠某个面板是否可见判断剧情完成 |
| 存档与迁移 | [状态序列化](../Game/scripts/cabin_state.gd)、[摘要](../Game/scripts/core/save_summary.gd)、[修复](../Game/scripts/core/save_repair.gd) | 正常三栏位在 `user://saves`。休息走 `save_next_day`。改字段时检查版本、缺省值、旧档、摘要及重存 |
| 画面与声音 | [界面工具](../Game/scripts/ui/psd_ui_helper.gd)、[音效入口](../Game/scripts/core/sound_events.gd)、[音效表](../Game/scripts/core/sound_bank.gd) | 透明热区调用 `make_invisible_btn` 时传实际可见节点给 `visual_targets`。音效核对事件名、触发时机、资源和播放总线 |

## 3　按要改的内容找源文件

| 需求 | 编辑入口与生效文件 | 需要一起检查 |
| --- | --- | --- |
| 台词、触发、人物站位 | 内容编辑器「剧情」，[剧情数据](../Game/content/dialogue.json) 和 [布局](../Game/content/dialogue_layout.json) | [演出规则](../Game/DIALOGUE.md)。分清立绘、随行字幕、电脑消息。测试触发前、触发后、重复进入和读档 |
| 待办与任务 | [任务表](../Game/content/quests.json) 和任务系统 | 条件对应的事件是否实际发生，旧档是否重复弹提示 |
| 物品、美术与占格 | [物品定义](../Game/content/items.json) 管 ID、形状、容量和行为。[物品表](../Game/content/物品表.xlsx) 中匹配 ID 的行可覆盖名称、稀有度、描述、贴图和基准价 | [读取顺序](../Game/scripts/items/item_catalog.gd)。站点实际报价和库存另查 [站点市场](../Game/scripts/cabin_markets.gd)。表格热更新只用于开发，发行版要重导 |
| 线路图外观或点击位置 | [地图布局](../Game/content/metro_psd_layout.json) → [正式地图](../Game/scripts/map/psd_rail_map.gd) | 贴图位置与点击热区分开。分别试电脑预览和正式导航 |
| 列车能否到站 | [行车网络](../Game/content/network_map.json)、[停运配置](../Game/content/line_availability.tres) → [路线规则](../Game/scripts/cabin_map.gd) | 还要查带教、能耗和应急补电。改站名先查存档与剧情引用 |
| 步行出口、建筑、拾取物 | 「站点与关卡」经 [场景桥接](../Game/scripts/exploration/street_editor_bridge.gd) 和 [街区编辑](../Game/scripts/exploration/street_graph_editor.gd) 写入正式场景与登记资源 | 检查入口、双向出口、落点、碰撞和拾取。保存总图会清空该页撤销历史。详见 [街景架构](../Game/EXPLORATION_ARCHITECTURE.md) |
| UI、装备与拖放 | [整备](../Game/scripts/ui/prepare_page.gd)、[储物网格](../Game/scripts/ui/draggable_locker_grid.gd)、[探索 HUD](../Game/scripts/ui/exploration_hud_overlay.gd) | 1280×720 逻辑画布与 3840×2160 子视口分开。按实际变换换算鼠标位置，不能把测试窗口的三倍比例写死到运行代码 |
| 美术替换 | [源文件](../Game/assets/source) 保留可编辑版本，运行图在 [textures](../Game/assets/textures) | 复用工程资产，保留透明边、锚点、动画帧序和资源标识。替换后查场景引用、脚本加载、编辑器预览和导出结果 |

独立编辑器和 Godot 可能写同一场景。修改前约定谁在保存，交接时先保存并查看差异，另一端重载后再编辑。新字段至少核对读取、编辑、保存、重开、游戏消费五处。编辑器能显示的值也可能被表格覆盖。

## 4　用换背包和电芯示范一次跨模块修改

1. 在江湾体育场购买大背包。核对 [交易控制器](../Game/scripts/commerce/trade.gd) 的货架、托盘和结算。结算成功才进入储物柜。
2. 从柜子拖到整备背包槽。`Equipment.plan` 先试放旧包与包内物品，`apply` 再更新状态。小包 5×4，大包 6×5。满包换小包失败时核对所有物品及原包。
3. 按 B 打开探索背包。检查第五行能拖放，手电与扳手间的空白不能命中。两页共用 [装备布局](../Game/scripts/ui/equipment_layout.gd)，存档仍沿用六格口袋。
4. 将备用电芯拖入 [C 槽](../Game/scripts/ui/suit_cell_slot.gd)，或收包按 C。实物换芯共用 `swap_cell`，原格留下旧电芯，计时回满。分别检查地库暂停、地表消耗、旧芯拒用。七号电池只给手电。
5. 撤离、休息、重新选档，核对背包、物品和进度。自动化用例见 [车厢转移](../test/cases/test_cabin_transfer.gd)。脚本中直接设定站点或模拟地库状态的断言不覆盖实际走完全程。

## 5　怎么验收

下表是按改动选择的优先用例。文件位于 [test/cases](../test/cases)，完整运行入口及依赖见 [测试说明](../test/README.md)。统一运行器的实际范围以 [run_tests.py](../test/tools/run_tests.py) 为准。

| 改动 | 优先用例 | 退出前再看一眼 |
| --- | --- | --- |
| 存档、经济、状态 | `test_menu_flow`、`test_save_management`、`test_commerce_flow` | 旧档、失败不覆盖、重开后余额与物品一致 |
| 物品、装备、拖动 | `test_item_sheet`、`test_equipment_storage`、`test_cabin_transfer`、`test_preparation`、`test_exploration_hud` | 满包、非法目标、跨容器、鼠标和快捷键 |
| 剧情、任务、通讯 | `test_story_lesson`、`test_story_dialogue`、`test_story_news`、`test_quest_system`、`test_pasocol_desktop` | 一次性奖励、分支回访、暂停与恢复 |
| 站点、地图、补电 | `test_network_runtime`、`test_psd_map_ui`、`test_emergency_charging` | 带教锁站、封站绕行、欠费、返程 |
| 关卡与编辑器 | `test_editor_authoring`、`test_street_graph_runtime`、`test_authored_streets`、`test_connected_district` | 编辑保存后重开，往返出口和站口撤离 |
| 按钮、音效 | 图形模式运行 [check_ui_audio.gd](../test/tools/check_ui_audio.gd) | 悬停、移出、点击、禁用、转场后重复触发。Dummy 音频驱动只能检查调用，听感需真机确认 |

从仓库根目录的测试副本执行，先按测试说明安装依赖并将 `GODOT_EXE` 设为 Godot 控制台程序路径。两条命令可独立选用。

```powershell
python test/tools/run_tests.py --godot "$env:GODOT_EXE"
& $env:GODOT_EXE --path Game --audio-driver Dummy --script (Resolve-Path test/tools/check_ui_audio.gd).Path
```

- 统一测试查 `test/results/<运行编号>/summary.json` 和分项日志。除退出码外确认结束标记、断言数、错误及警告。`test_state.gd` 是由 `test_menu_flow.gd` 加载的套件，直接当主循环运行会弹窗。
- 用测试档或隔离副本。菜单槽位、直接启动 Home 的回退路径、预览和测试器各有自己的路径。不要把日常玩家存档当测试数据。

## 6　合并与交付

- 先确定源分支、目标、工作树、提交和未提交改动。按功能列出两边修改。以本次明确的分工处理冲突，历史上内容分支和美术分支的取舍不自动沿用。
- 场景合并后逐项检查脚本、节点路径、信号、资源 UID、导出属性与外观。特别复查编辑器写回、热区、动效、音效和旧档。合并报告写明双方差异、最终选择、验证及遗留。
- [仓库导出预设](../Game/export_presets.cfg) 当前为 `embed_pck=false`。按此导出要交付 EXE 与配套 PCK。单文件试玩需要在构建副本显式启用内嵌，检查内容表、存档排除项和开发插件。工程源码包包含可编辑工程、工具、文档与测试，排除个人存档、缓存和本机配置。工具 EXE 按 [工具打包说明](../tools/build/README.md) 保留依赖目录。
- 发布前从干净目录启动试玩，并用另一份解压副本打开源码工程。尚未执行的检查标成未验证。交接更新 [HANDOFF](../HANDOFF.md)，不要把未提交、已提交、已推送、已合并或已导出混为同一状态。
