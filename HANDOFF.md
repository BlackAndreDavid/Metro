# 终末地铁：项目交接与持续工作记录

## 2026-12-18 车厢便装玩家与镜头

- 范围与基线：`Metro-content`，`a37ec3f`，保留此前街道出站、镜头和编辑器改动。操作和场景入口见 [Home 车厢](Game/README.md#home-车厢)。
- 完成：单节分层车厢及扩建总览复用可编辑的便装 V5 玩家。A/D 或左右键恒速走动，镜头限位跟随，保留拖看和家具点击。移动与动作倍率独立，切页在本次游戏内保留站位和镜头，装修不启用玩家。原 PSD 和 Spine 工程不动。
- 后续按作者要求从原版 `player_walk_v5.spine` 重导，撤销单脚 IK 修正及走路帧的额外下移。逐帧核对 105 帧，48 帧待机与此前完全一致，左鞋底接地抽样均在第 508 行。这次只换贴图，未重跑下列游戏测试。
- 验证：Godot 4.7.2 在 Z 盘隔离副本执行 `--headless --path Game --script test/cases/test_*.gd` 对应单项，车厢玩家 22、Home 32、扩建 56、家具 43、装修 26、设置 14、交易 30、探索 HUD 36、原生街道 47 项通过，车厢启动冒烟通过。实机渲染检查单节两端与双节总览，逐帧抽查左鞋底着地点。未跑全部仓库用例。
- 遗留与状态：美术比例和脚感待作者确认。已本地提交至 `Metro-content`，未推送。

## 2026-12-18 地铁站独立出站落点

- 正常出站时，玩家脚底采用地铁站 `Arrival` 标记的横纵坐标。该站所在街道的室外行走持续使用标记高度，离开后回到该街道室外会恢复这个高度。障碍与交互判定沿用各自区域的 `Floor Y`，横向落点受行走范围和碰撞限制。
- Godot 4.7.2 无头验证：原生街道 47 项、探索 HUD 36 项和探索系统 35 项通过。按当前街道 1 布局实测从 `(603, 691)` 出站，右走 187.5、向左跑 275 个街道坐标单位，全程保持 `Y = 691`。回归覆盖切街、切建筑剖面、进出地库后恢复站外高度。

## 2026-12-18 原生街道镜头横向居中

- 原生街道根节点的 `Center Player Horizontally` 默认开启。镜头在 `Camera Limits` 内逐帧对齐玩家横坐标，玩家换向时维持画面中线。关闭该项可使用跟随死区与响应曲线。纵向中心及视野宽度继续按街道配置缓动。
- Godot 4.7.2 无头验证：原生街道 43 项和探索 HUD 36 项通过。新增断言覆盖向右走、向左换向和镜头边界，未进行手工画面验收。

## 2026-12-18 原生街道的可编辑玩家

- 基于 `Metro-art` 的 `978ae1d`。将美术预览工程 `Arts/Player/高级防护服_Godot预览/Godot` 的动画图集和起步、行走、落脚、停步逻辑接入原生探索。普通与加强防护服先共用图集，整备选择通过 `gear.heavy` 选择对应贴图槽。
- 玩家场景位于 `Game/scenes/exploration/authored/pieces/exploration_player.tscn`。在检查器分别调走路、跑步和动画倍率，根节点缩放控制人物大小。街道 1 预放了可移动的人物比例预览，运行时由探索场景中的实际玩家实例负责显示。旧地图预览沿用已有默认移动参数。
- Godot 4.7.2 验证：原生街道 40 项、探索系统 35 项、探索 HUD 36 项、玩家专项 11 项均通过。无头编辑器探针验证人物显示和两套贴图预览可切换，未做手工画面验收。

## 2026-12-15 电脑桌面 `pasocol-fin.psd` 1:1 迁移（`Demos/Metro-main-1213/Metro`）

在 `Demos/Metro-main-1213/Metro` 中直接完成 [UIs/pasocol/pasocol-UI/pasocol-fin.psd](../../../UIs/pasocol/pasocol-UI/pasocol-fin.psd) 电脑桌面 UI 的 1:1 迁入与交互接线：

- 新增导出脚本 [tools/art/export_pasocol_psd.py](tools/art/export_pasocol_psd.py)，将 `desktop_bg.png`（`3840×2160`，含 `lLit` 与 `SoftLight` 原生混合）、`screen_frame.png`、3 个桌面图标（`ico_todo.png`、`ico_contact.png`、`ico_map.png`）、`emoji_bar.png`、`todo_panel.png`、实心/空心复选框 `checkbox_checked/unchecked.png`、`map_frame.png` / `map_header.png`、`contact_panel.png` / `contact_row_0..2.png` / `unread_dot.png` 导出至 `Game/assets/textures/ui_pasocol/`，布局与字体规范写入 [Game/content/pasocol_psd_layout.json](Game/content/pasocol_psd_layout.json)。
- 从 `NotoSansSC-VF.ttf` 补齐实例化静态字重 [Game/assets/fonts/NotoSansSC-Regular.ttf](Game/assets/fonts/NotoSansSC-Regular.ttf)（`wght=400`），与 `Bold`/`Medium` 共同构成三档字重。
- 新增 [Game/scenes/ui/pasocol_desktop.tscn](Game/scenes/ui/pasocol_desktop.tscn)、[Game/scripts/ui/pasocol_desktop.gd](Game/scripts/ui/pasocol_desktop.gd) 与自适应下采样着色器 [Game/assets/shaders/supersample_downscale.gdshader](Game/assets/shaders/supersample_downscale.gdshader)：采用原生 `3840×2160` `SubViewport`（按 `1/3` 缩放接入 `1280×720` 并配 3×3 超采样），严格保留 PSD `48 / 36 / 24 / 18 px` 字号与 `Tracking 100 / 50` 字距。
- 接入 [Game/scripts/home.gd](Game/scripts/home.gd) `show_computer()`，桌面仅保留 3 个新功能：`待办清单`（默认收起，点图标展开；按 `state` 动态生成 3 条待办且首条默认已完成实心勾选，支持点击切换）、`联系终端`（默认收起，点图标展开；动态未读红点与详情查看）、`线路图`（桌面 `线路图` App 图标与默认展开的左下 `线路图` 实时小组件点击均跳转全屏 PSD 线路图 `home.show_map()`）。
- 本轮验证（Godot 4.7.2）：`test_network_runtime.gd`、`test_item_map_flow.gd`（20/20）、`test_home_flow.gd`（32/32）、`test_commerce_flow.gd`（30/30）、`test_preparation.gd`（37/37）、`test_psd_map_ui.gd`（239/239）、`test_pasocol_desktop.gd`（15/15）全部通过；`1280×720` OpenGL 实机截图确认默认收起状态与双窗展开状态均与 `pasocol-fin.psd` 一致。未在真实 4K 全屏显示器上做手工体验验收。

## 2026-12-13 线路图 PSD 1:1 还原与交互接入（`Demos/Metro-main-1213/Metro`）

本副本由 `Metro-main-1210` 复制新建，已将 `UIs/metro_line/metro_line.psd`（3840×2160）的分层视觉完整接入线路图界面（保持 `1280×720` 逻辑视口与 `3840×2160` 4K 输出 `3:1` 对齐，保留原 `Metro-main-1210` 未改动）：

- 新增导出脚本 [tools/art/export_metro_line_psd.py](tools/art/export_metro_line_psd.py)，将 PSD 导出的切图（`screen_bg.png`、`grid.png`、`dark_angle_0/1.png`、`screen_frame.png`、`selected_badge.png`、`info_board.png`、`lightning_icon.png`、`move_button.png`、`route_arrow_dir.png`、4K 分块 `line_grey` / `station_symbols` / `station_names` 及全部 22 条带外发光与描边的高亮线路 `line_hi_*`）写入 `Game/assets/textures/ui_metro_map/`，并将 76 个 Demo 站点坐标与官方英文名写入 `Game/content/metro_psd_layout.json`。
- 新增柔光着色器 [Game/assets/shaders/soft_light.gdshader](Game/assets/shaders/soft_light.gdshader) 复现 PSD `dark_angle` 柔光混合；新增 [Game/scripts/map/psd_rail_map.gd](Game/scripts/map/psd_rail_map.gd) 与 [Game/scripts/map/connector_overlay.gd](Game/scripts/map/connector_overlay.gd)，重构 [Game/scenes/map/network_page.tscn](Game/scenes/map/network_page.tscn) 与 [Game/scripts/map/metro_map.gd](Game/scripts/map/metro_map.gd)。
- 交互与数据规则：保留全图灰线与全部站名显示，当前仅开放 `四平路`、`抚顺路`、`江浦路`、`同济大学`、`国权路`、`江湾体育场`、`复旦大学`、`五角场` 8 个可交互站点（并在 [Game/content/network_map.json](Game/content/network_map.json) 补全 `江湾体育场`、`复旦大学` 路由节点）；点击站点后平滑缩放并居中至左侧可视中心 `(443, 360)`，点亮该站所属线路，动态连接黄色发光引导折线，并在右侧刷新 `站内交易表`（收购）/ `站内出售表`（出售）/ `设施与情报` / `移动到 XX`；支持左键拖拽平移与滚轮缩放；HUD 仅保留左上角「返回」按钮。
- 字体与物价：在 [Game/assets/fonts/](Game/assets/fonts/) 生成静态 `NotoSansSC-Bold.ttf` 与 `NotoSansSC-Medium.ttf` 应用于除地图站名图层外的全部界面与面板文字；在 [Game/content/items.json](Game/content/items.json) 新增 `gauze`（纱布）、`dressing_pack`（换药包）、`comm_module`（车载通讯模块），并在 [Game/scripts/cabin_markets.gd](Game/scripts/cabin_markets.gd) 配置 8 站供需报价。
- 本轮验证（Godot 4.7.2）：`test_network_runtime.gd`（`NETWORK_RUNTIME_OK`）、`test_item_map_flow.gd`（20/20）、`test_home_flow.gd`（32/32）、`test_commerce_flow.gd`（30/30）、`test_preparation.gd`（37/37）、`test_psd_map_ui.gd`（239/239）全部无错误通过；实机 `1280×720` OpenGL 截图检查了四平路、同济大学、复旦大学、江湾体育场视觉与面板联动效果。未验证真实 4K 全屏实机显示及全套 27 项非地图测试。

## 2026-12-10 交易、仓库 UI 与旧界面排查

本轮直接修改当前 UI v2：交易窗口、柜子与背包、预备仓库及其他家具储物的全屏入口使用整备页同源车厢背景和灰色面板；顾客、站点、订单、价格、仓库与背包仍使用原状态。共享物品格改为中性灰，仓库与背包按容器真实尺寸缩放并居中，装修里的窄侧栏仍保持独立布局。新增 `Game/scripts/ui/metro_artwork.gd` 管理共享背景。游戏内部 1280×720 视口检查交易、柜子和预备仓库；Godot 4.7.2 隔离回归 commerce_flow 30/30、equipment_storage 43/43、preparation 37/37、home_flow 32/32、exploration_hud 35/35。未完成真实 4K、各分辨率和全路径人工拖放验收。

旧 UI 静态排查（不是对所有状态的实机验收）：

- 装修主场景和临时仓库仍基于 `Game/scenes/game/home_backdrop.tscn` 的旧车厢交互，`Game/scenes/construction/construction_mode.tscn` 的面板和按钮仍有旧深紫样式；建造面板及装修中的窄侧储物页也未按整备页重做。
- 车辆充电、电池充电、技能、休息、教学及结束页面仍主要使用 `Game/scripts/home.gd` 的旧通用模态布局，仅部分配色及共享控件更新；地表汽车拆解面板仍有旧深紫色条目。
- 站点线路图虽接入灰色底图与动态站名，但线路几何尚未按 PSD 重绘；新闻弹窗保留旧通用卡片布局。
- 地表探索的柜子交互面板、NPC 对话、交易人物对话弹窗，以及游戏设置面板仍沿用各自的原有布局/控件，需要单独视觉核查和统一。
- 探索 HUD 和背包已有局部改动，但仍有旧面板资源；旧街道的场景绘制仍含暗紫色。共享格子的改色不等于这些页面整体完成。
- 多节车厢仍会回退到旧 `HomeBackdrop`；单节分层车厢与装修的数据和表现尚未统一。历史横版原型作为单独场景保留，非主入口。

## 2026-12-10 探索背包布局修正

探索背包展开面板从右侧改至左侧，位于背包按钮上方，与右下角装备栏分离；调整面板内滚动区、操作按钮和提示文字，物品和装备仍使用原状态及拖放逻辑。标准和原生街道均继承该布局。Godot 4.7.2 隔离存档运行 exploration_hud 35/35、equipment_storage 43/43；游戏内部 1280×720 视口截图检查了两种街道的展开布局。未进行真实 4K 或全路径手工拖放验收。

## 2026-12-10 UI 二次调整（进行中，未验收）

本目录由 Metro-Metro-art_1210_UI 复制，未修改源副本。已移除家园中的原车厢切换按钮，添加家园暗角，并将探索界面的装备栏、背包按钮及体力条移到更接近 real_scene 设计稿的区域。此为局部调整，尚未完成装修使用新版车厢、线路图按 PSD 重绘、所有旧界面与暗紫色清理，也未完成 UI 的实机视觉和交互验收；不可将此副本视为最终版。

本轮 Godot 4.7.2 隔离测试：home_flow 32/32、preparation 35/35；exploration_hud 29/32，3 项因测试仍要求旧 HUD 位置而失败，尚未完成视觉和交互验证，不应擅自视为已通过。

续作：将 HUD 位置断言调整为新设计位置，exploration_hud 32/32；home_flow 32/32、preparation 35/35、network_runtime 与 commerce_flow 30/30 通过。部分旧 UI 深紫色底色改为灰色；仍需逐界面检查。PSD 的“线路图”分组包含独立的“02 线路”“03 站点符号”和已栅格化的“04 站名”，而当前网络图使用独立的站点坐标和路由数据；尚需重新校准，不能只贴图替代可点击的真实站点。装修仍使用旧 HomeBackdrop 与动态家具系统，新车厢是静态分层美术，不可简单替换而丢失拖放能力。真实 4K 和用户交互尚未进行图形验收。

> 每次开工先读本文；每次收工更新“当前状态”“验证记录”“待办”和“最近交接记录”。本文与源码一起版本管理，供本地开发者及后续 AI 助手交接。
>
> 最近维护：2026-12-11（北京时间）。UI 协作分支的游戏出站统一使用 Godot 原生街景，当前五站可出站。

## 2026-12-10 UI 首版副本交接

本目录是从 `Metro-Metro-art_1201` 单独复制的 UI 首版工程，不是 Git 分支；原 Demo 未被本轮修改。下方 2026-11-30 的状态、分支和验证记录为源工程的历史交接，不代表本副本已通过相同验收。

### PSD 来源与接入

四份来源按文件最后修改日期选取，并在原素材目录的文件名末尾加上日期：

- `../../UIs/explore_preparation/explore_preparation_20261210.psd`：出站整备。排除设计稿内静态文字和样例格后导出背景，仓库、背包、装备、防护服费用、当前站点和出发仍绑定游戏状态。仓库、背包、装备从左至右排列。
- `../../UIs/pasocol/pasocol_20261210.psd`：电脑桌面视觉。界面文字和可用功能由工程动态提供；未实现的功能不应作为可用操作宣传。
- `../../UIs/metro_line/metro_line_20261210.psd`：地铁线路界面参考；站名、站点和路线须依赖工程实际数据动态显示，不能使用设计稿静态站名图替代。
- `../../UIs/real_scene/real_scene_20261210.psd`：地表探索界面的视觉参考，包括小地图等 HUD 元素；数值和交互以实际游戏状态为准。

全局主题位于 `Game/assets/ui/metro_theme.tres`，字体为工程内 HarmonyOS Sans SC Regular / Bold。整备背景在 `Game/assets/textures/ui_1210/`，其余 UI 纹理在 `Game/assets/textures/ui/`。PSD 含大量栅格化文字，动态内容应继续使用 Godot 文本或代码绘制。

### 画布与验证边界

`project.godot` 保留 **1280×720 逻辑视口**，配置 **3840×2160 窗口输出尺寸覆盖**和 `canvas_items` 拉伸，避免改写原游戏坐标、命中区域和存档逻辑。它不是将所有界面坐标重排为 3840×2160；实际全屏尺寸还取决于显示器与窗口模式。4K 显示器、窗口缩放、不同 DPI 下的清晰度及点击命中仍需实机检查。

本轮已在隔离存档运行的 Godot 测试：`equipment_storage` 43/43、`preparation` 35/35、`exploration_hud` 32/32、`item_map_flow` 20/20、`commerce_flow` 30/30。自动回归不等于所有屏幕、鼠标路径、手感及视觉效果已完成验收；其他测试以本轮最终记录为准。

追加验证：`home_flow` 32/32、`menu_flow` 18/18、`settings_input` 14/14。以隔离存档和 1280×720 游戏内部视口检查主菜单、电脑桌面、线路图和整备页；电脑新闻及线路图标、整备关闭按钮的鼠标事件已验证。移动了电脑返回及整备关闭按钮以避让设置按钮；缩小狭窄格位的物品名以改善截断，完整名称仍可通过悬浮提示查看。这些检查不等于真实 4K 或所有页面、状态及拖拽路径已通过视觉验收。

待人工验收：电脑桌面和线路图的文字可读性与实际交互；整备页仓库/背包/装备拖拽、费用和滚动站名；地表 HUD、小地图和探索交互；菜单、设置、交易、装修、储物等未单独提供 PSD 的界面是否在各种状态下风格统一；真实 4K 与其他显示比例下字体、边界和鼠标命中。不得把旧版测试或本轮部分测试记为全量验证通过。

## 1. 项目最终目标与当前定位

项目名 **Metro／终末地铁**，仓库：<https://github.com/BlackAndreDavid/Metro>。

目标是制作以上海末日地铁为背景、以车厢为移动基地的生存经营游戏，形成以下循环：

**经营交易／管理资源 → 装修和扩建车厢 → 选择站点与整备物资 → 地表探索、战斗和收集 → 返回基地、结算并推进人物事件。**

内容应尽量由独立桌面编辑器配置，支持协作者持续制作物品、家具、建筑、怪物、站点和客户/NPC 剧情；测试器负责快速修改数值、生成物品和验证效果。美术源文件与运行素材分离，常用交互、储物和高亮规则复用。

目前是**可玩的开发原型**，主要系统和工具框架已经接通。完整剧情、最终关卡规模、最终平衡、正式美术覆盖率和发布验收标准尚未确定，不能据此认定整款游戏已完成。

## 2. 当前状态：下次从这里接手

| 项目 | 已核对状态 |
| --- | --- |
| 日常工作分支 | `Metro-function`，后续功能开发和交接文档维护默认在此进行 |
| 最近功能 | 五站原生出站场景、三条已连接的示例街道、可实例化部件、相机与视差、九格小地图、分层车厢及线路停运配置 |
| 本轮开发基线 | 本地 `Metro-function` 从已同步的 `main`（`58a949e`）创建 |
| 其他协作分支 | `Metro-art`、`Metro-content` 均为 `7f82d22`，尚未包含 `ecbcb8d` 的储物组件更新 |
| 工作区基线 | 更新 `main` 前的本地修改存入 stash，未应用到本轮分支 |
| 最近需求完成情况 | 新整备入口接通三街道、站口撤离、建筑剖面与拾取、地库暂停和离场重置探索时限 |
| 当前交接任务 | 用 Godot 检视器调整示例布局、站点对应关系及美术细节，按后续安排扩展正式街区 |
| UI 协作分支专项 | 已确认清理、HUD 遮挡修复和原生街景出站，发布目标为 `metro-art-ui-v2` 及 `Metro-art`。三种窗口尺寸与五站验证见最近交接记录 |

分支用途约定：`Metro-art` 做美术，`Metro-content` 做内容，`Metro-function` 做功能和相关文档。`main` 的特殊修改需按用户当次指示执行；上一次储物改造曾按明确指示先在 `main` 完成，再同步回 `Metro-function`，不是以后所有任务的默认流程。

本地端完成修改和验证后默认把改动留在工作区，由用户调试确认后手动提交。只有用户当次明确要求才执行提交；推送也须有当次明确指令。此约定替代此前的自动提交和推送授权。

协作者能否推送取决于仓库写入权限和分支保护；仅有读取权限时使用 Fork／Pull Request。与其他分支合并前先获取远端、检查差异；保留已编辑的素材绑定、占位及内容数据，不能用旧基准覆盖。

## 3. 已完成到什么程度

| 系统 | 当前实现与边界 |
| --- | --- |
| 主流程与存档 | 主菜单、开始/设置/退出、三个存档栏位、命名基地、读取、删除二次确认、备份修复；正常入口进入 Home |
| Home 车厢 | 车厢与背景分层、家具独立交互、统一描边、功能提示、设置面板；拖动视角偏离限制10%，松手回到最近车厢中心 |
| 装修 | 独立场景，不继承 Home 工具栏；选择家具、长按0.5秒拖动、临时收纳、建造、确认分解、扩建和退出检查；储物格在左侧非模态显示，支持直接拖入/拖出物品类家具 |
| 家具规则 | 同一三态占位矩阵、实物/墙面两层、支撑和最近占位格距离、门窗保留、每车厢初始门窗；悬挂物单一可调锚点，参考格不限制挂点容量 |
| 物品与储物 | 不规则占位、旋转/镜像、拖拽、整理和快速转移；储物类标签与可配置容量；物品/家具共用储物组件；失败操作保留原物品 |
| 出站整备与装备 | 保留防护服租赁，工具通过仓库拖拽选择；仓库左、背包储物区中、装备位置右侧纵排；格子统一尺寸，背包页内含整理/转移按钮 |
| 交易 | 独立交易窗口、4位客户素材、从左进入/向右离开、类别订单和具体物品权重、预算、数量区间、确认交易、送客、每日客流限制与同一顾客每日去重 |
| 人物事件 | 单次见面多轮对话/回答、条件和效果、跨日进度、好感度、红/黄/蓝/无阵营及信任度；交易和探索 NPC 共用对话系统 |
| 地图与探索 | 独立线路图；正常出站仅加载已登记的 Godot 原生街景。未配置原生站口时提示并禁用出发 |
| 原生街道 | 邮电新村、四平路、同济大学、五角场和四川北路可从整备页出站，沿用随身物资、探索时间及撤离规则。搭建方法见 [Godot 街道搭建](Game/README.md#在-godot-搭建街道) |
| 探索生存 | 体力与跑步、脚步声、视觉/噪声警觉、敌人类和变异老鼠、扑击扣时与减速、照明和拾取、时间条、背包展开及单件主动道具 |
| 内容编辑器 | 独立 Qt WebEngine 窗口，内部复用 HTML/JS 和本机服务；线路/贴图层、顾客/剧情、物品、家具、建筑、怪物、站点关卡；按编辑项保存、红/绿按钮、离开未保存提示 |
| Godot 接入 | 内容编辑器与测试器均有项目插件启动入口、解释器自动查找、双向路径登记、单实例和本机连接校验 |
| 测试器 | 独立 Qt Widgets 窗口，列出/修改已有数值和布尔值、生成物品、启动测试游戏、隔离测试存档；不是任意脚本执行器 |
| 美术工具 | 风格提示词、2～3候选、筛选、区域中位色/像素块多数色精简、裁剪和 Aseprite 导出；最终视觉和动画连续性仍需人工检查 |
| 打包 | 提供 PyInstaller 脚本和 Windows Actions 工作流；不能把 Linux 验证等同于当前提交的 Windows EXE 已验收 |

游戏地表入口以 `Game/scenes/exploration/authored/street_district.tres` 中的原生站口为准。`Game/content/registry.json` 的 `shared_map` 用于独立内容编辑器预览。

## 4. 已确认的设计约定：不要改回旧版本

### 装备与储物

- 四个装备位置：头盔、背包、口袋、主动。头盔随防护服租赁选择变化。
- 背包栏是3×4的装备占位区；实际储物空间由放入的**储物类物品**决定，二者不是同一个尺寸。
- 小背包5×4、大背包6×5，只是两条目录定义；禁止重新写死“只有这两个ID才能扩容”。
- 口袋为2×2储物格；主动位为2×2且只容纳**一件物品**，空格使用。
- 没装备储物类物品时，没有装备格之外的背包储物空间。取消的是“选择背包”选项，不是背包储物格本身。
- 装备/换装后自动展开中间储物页；卸下后折叠。卸下前要清空；容量不足的换装不得丢弃物品。
- 正常预备仓库互动与其他储物家具相同；**点击车门才进入整备/探索流程**。
- 储物容量独立于物品占位，配置为 `tags: ["storage"]` 和 `storage: {"width": 5, "height": 4}`；编辑器范围1～16。
- 新基地的家具容量从目录读取；目前预备仓库目录为6×4。历史代码固定8×6，旧档无容量快照时保留该历史空间。保存使用已有 `storage_sizes` 记录实际家具容量。
- 装修面板只管理储物内容，**不显示或调节储物格行列**；容量在内容编辑器设置。

### 装修、高亮与层次

- 同一家具同一位置只有空置/实物/墙面三种状态，用一个矩阵保存。编辑时选类型，左键添加，右键删除。
- 不同家具的墙面格和实物格可以前后重叠；实物在前、墙面在后。
- 没有墙面占位的家具，需要地面或其他平整实物格承托；混合家具的实物部分也能承托其他家具。
- 家具距离按最近占位格边缘判断，不按中心点判断；数值来自目录配置，勿恢复聊天中的过时尺寸/距离。
- 全车至少保留一个车门和一个车窗。分解储物家具前须清空；结束装修前须清空临时收纳仓库。
- 悬挂物必须且仅有一个锚点，对齐车厢挂点；当前四个车厢挂点。白色参考格不参与实物/墙面占位或挂点容量计算。
- 家具功能提示必须盖过 Rail；探索/整备页面不能被门、栏杆或家具遮挡。设置按钮属于 Home 场景。
- 原生GUI命中由节点顺序、`mouse_filter` 等决定，单改 `z_index` 不等于修好按钮交互。

### 美术临时素材标准

1. 保存统一画风提示词，后续复用；原始要求为像素风。当前实现预设在 `tools/art/style.json`。
2. 按物品及用途先生成描述，再生成2～3个候选。
3. 结合所需功能选最佳图，保留最佳原图，删除未选候选；自动技术评分不能替代人工语义检查。
4. 大块相似颜色区域统一重上色，工具采用通道中位数；确定最小像素块，每块采用占比最大的颜色，不采用平均色。
5. 动画统一帧间尺度、包围盒、调色板和落脚点，人工检查动作连续性。
6. 每位客户独立文件；源文件与运行图分离。裁剪透明空白后同步调整原点/绑定，保持游戏中位置正确。
7. 工具放 `tools/`；已拆临时 Aseprite 放 `Game/assets/source/temp/`，对应运行图放 `Game/assets/textures/temp/`。

## 5. 代码和内容从哪里找

```text
Metro/
├─ HANDOFF.md                   本文：当前状态、约定、验证和下一步
├─ AGENTS.md                    后续AI开工/收工的最低工作约定
├─ README.md                    项目入口
├─ Game/
│  ├─ project.godot             Godot项目；不要打开旧Demo目录
│  ├─ scenes/                   ui、game、construction、map、commerce、exploration、items
│  ├─ scripts/                  状态、页面、规则、交互及绘制
│  ├─ scripts/storage/          通用储物组件
│  ├─ content/                  JSON定义、站点登记和关卡
│  ├─ assets/source/            Aseprite和生成源图
│  ├─ assets/textures/          运行素材
│  └─ addons/                   Godot AI、Metro编辑器、Metro测试器
├─ tools/editors/               独立内容编辑器及内部界面/服务
├─ tools/tester/                原生测试器
├─ tools/art/                   风格预设及美术工具说明
├─ tools/build/                 Windows工具打包
└─ test/                        用例、检查工具；results为忽略的本机输出
```

| 要调整的内容 | 优先阅读 |
| --- | --- |
| 游戏入口/三个存档/删除修复 | `Game/scripts/core/game_session.gd`、`core/save_repair.gd`、`ui/save_select.gd` |
| Home页面调度与共享状态 | `Game/scripts/home.gd`、`cabin_state.gd` |
| 储物定义、校验、整理 | `Game/scripts/storage/storage_component.gd`；`items/item_definition.gd`、`furniture_definition.gd` |
| 装备交换与原子回滚 | `Game/scripts/items/equipment_rules.gd` |
| 储物格拖放与整备布局 | `Game/scripts/cargo_grid.gd`、`ui/exploration_setup.gd`、`exploration/loadout_bar.gd`、`equipment_slot.gd` |
| 装修与家具规则 | `Game/scripts/construction/`、`items/furniture_catalog.gd`、`items/furniture.gd` |
| 交易与剧情 | `Game/scripts/commerce/` |
| 探索 | `Game/scripts/exploration.gd`、`surface_block.gd`、`exploration/`、`content/exploration_building.gd` |
| 物品/家具/怪物/客户内容 | `Game/content/items.json`、`furniture.json`、`enemies.json`、`customers.json` |
| 线路和站点 | `Game/content/network_map.json`、`stations.json`、`registry.json`、`levels/` |
| 编辑器表单与数据校验 | `tools/editors/catalogs.js`、`furniture_editor.js`、`server.py`；保存状态在 `save_sessions.js` |
| 桌面和Godot连接 | `tools/editors/desktop.py`、`Game/addons/metro_content_editor/`；测试器对应 `tools/tester/` 和 `addons/metro_tester/` |

架构上，Home持有共享状态；装修与线路图是独立同级场景。探索世界目前主要由 `Control` 与 `_draw()` 实现，不是现成的 `TileMap`／`CharacterBody2D` 物理世界。不要为简单修复直接重做整套渲染或物理架构。

更详细的职责和操作见：

- [游戏玩法与存档](Game/README.md)
- [工程架构](Game/ARCHITECTURE.md)
- [探索详细架构](Game/EXPLORATION_ARCHITECTURE.md)
- [编辑器操作手册](tools/editors/README.md)
- [测试器](tools/tester/README.md)、[美术工具](tools/art/README.md)、[打包](tools/build/README.md)、[测试](test/README.md)

旧说明可能保留早期尺寸或界面描述；遇到冲突，应核对最新用户指令、当前目录数据、源码与测试，再更新相关文档，不能只照抄旧说明。

## 6. 迁移到本地：首次准备

### Windows（推荐流程）

需 Git、**Godot 4.7.2**、Python **3.10+**。建议先保持当前引擎版本，升级另开任务验证。

在 PowerShell 中：

```powershell
git clone --branch Metro-function https://github.com/BlackAndreDavid/Metro.git Metro
cd Metro
py -3 -m venv .venv-editor
.\.venv-editor\Scripts\python.exe -m pip install -r tools/editors/requirements-desktop.txt
```

该依赖包含 Pillow 和 PySide6，可启动内容编辑器与测试器；项目美术脚本也使用 Pillow。运行游戏本身不依赖这套Python环境。

设置自己的Godot路径并打开工程：

```powershell
$GodotExe = "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
& $GodotExe --editor --path Game
```

也可从Godot项目管理器导入 `Game/project.godot`。首次等待导入完成后按F5：主菜单 → 开始 → 新建/读取存档 → Home。F6只运行当前场景，不能代替主流程验收。

独立程序可从Godot已启用的插件面板启动，或从仓库根目录执行：

```powershell
.\.venv-editor\Scripts\python.exe tools/editors/desktop.py --project Game
.\.venv-editor\Scripts\python.exe tools/tester/desktop.py --project Game
```

两个命令各开一个程序；实际使用时分别运行。文件管理器入口在 `tools/editors/启动内容编辑器.cmd`、`tools/tester/启动测试器.cmd`。

**已知本地启动差异：** `Game/打开编辑器.cmd` 和 `Game/启动Demo.cmd` 仍含历史 `Z:\soft\...` 引擎路径。前者支持 `GODOT_EXE` 环境变量，后者脚本内直接设置路径。初次迁移优先使用上面的显式命令或Godot项目管理器；这次交接没有修改启动器。

### macOS / Linux

```sh
git clone --branch Metro-function https://github.com/BlackAndreDavid/Metro.git Metro
cd Metro
python3 -m venv .venv-editor
.venv-editor/bin/python -m pip install -r tools/editors/requirements-desktop.txt
/path/to/godot --editor --path Game
.venv-editor/bin/python tools/editors/desktop.py --project Game
```

将Godot可执行文件换成本机路径。桌面程序需要图形桌面；无显示环境按测试手册使用无头用例。

### 不要复制云端绝对路径和缓存

- 新建本机 `.venv-editor`，不复制云端虚拟环境。插件会自动查找项目环境并建立双向路径；自动查找不负责安装依赖。
- 保持仓库下 `Game/` 与 `tools/` 并列；打开项目后核对插件连接的确是这份Game。
- 不迁移 `.godot/`、`__pycache__/`、`.projects.local.json`、`editor-settings.local.json`、`tester-settings.local.json` 及旧机器的启动覆盖路径。
- `.uid`、贴图 `.import`、Aseprite源图和运行图都要保留；首次导入缓存缺失是正常现象。
- 正式存档在Godot `user://saves/slot_1.json` 至 `slot_3.json`，不等于仓库的 `Game/saves/`。若要继续云端旧进度，需另行备份并迁移实际用户数据，Git克隆不会携带它们。
- 在Godot中用“项目 → 打开用户数据文件夹”定位本机存档；设置在 `user://settings.cfg`。测试器使用 `.godot/metro-tester/saves/` 隔离档。
- `godot-ai` 的MCP服务警告与Metro编辑器启动问题分开排查，不要为解决后者改动无关第三方插件。

## 7. 怎么验证，以及最近验证过什么

### 本地完整回归

Windows：

```powershell
.\.venv-editor\Scripts\python.exe test/tools/run_tests.py --godot $GodotExe
```

macOS / Linux：

```sh
.venv-editor/bin/python test/tools/run_tests.py --godot /path/to/godot
```

成功应退出0；查看本轮 `test/results/<UTC时间-编号>/summary.json`，不能只看最后一行日志。统一入口当前27组，包括游戏流程、存档、装修、装备、探索、原生街道、编辑接口、Godot桥接和原生测试器。按修改范围选择有意义的专项；共享状态/存档/储物/跨模块改造应运行完整回归。纯文档不需要运行游戏全套。

额外界面检查使用 Playwright；部分现有浏览器脚本写死 `/usr/bin/chromium` 或云端Godot路径，在本地先按 [测试说明](test/README.md) 调整。浏览器检查是内部界面测试，正常用户入口仍为独立程序。不要把云端命令原样复制成Windows命令。

### 已有证据（历史验证，不代表已在本机重测）

| 基线 | 结果 | 云工作区留下的本机证据 |
| --- | --- | --- |
| `ecbcb8d` 的储物改造 | 全部26组通过 | `test/results/20261122T111350Z-d268fe4d/summary.json` |
| 同次实际窗口检查 | 44项通过 | `test/results/storage-component/render.log`、`verification.json` |
| 同次编辑器交互 | 储物标签/容量保存、取消及家具界面检查通过 | `test/results/preview-layers/`、`test/results/furniture-editor/` |
| 本次交接文档 | 核对远端、源文件、入口、依赖和历史测试记录；检查文档链接与差异 | 本次Git提交；未重新运行游戏测试 |

`test/results/` 被忽略，以上历史证据**不会随新克隆下载**；本地需重新运行并留下自己的结果。历史测试未覆盖所有主观视觉、声音、玩法平衡和目标平台行为。

迁移后人工冒烟至少包括：新建/读取档 → 设置按钮 → 仓库/车门入口 → 储物类物品装备及转移 → 装修拖放/支撑/退出 → 交易确认/送客 → 探索跑步/拾取/主动道具/撤离 → 编辑器保存与Godot连接 → 测试器生成物品且正式档不变。

## 8. 待办与本地接手建议

以下是接手检查和示例街区以外的后续工作：

1. **首先做本地冒烟与依赖验证。** 记录操作系统、Godot/Python版本、实际失败日志；不要把首次导入或路径失效当成存档损坏。
2. **复核 UI 协作分支的显示适配。** 新旧街道 HUD 已通过 1920×1080、3840×2160 和 1600×1000 窗口检查。物理 4K 显示器上的全屏显示和其他页面仍待验收。
3. **目标平台打包验收。** Windows构建按 [打包说明](tools/build/README.md) 执行；没有本轮产物时不要声称已有可交付EXE。
4. **持续补内容与美术。** 完整站点、剧情事件、怪物和正式素材量仍需策划；测试通过不能替代内容验收。
5. **逐步校正文档。** 本文记录最新交接状态；遇到旧README与当前配置不一致时顺手修正相关条目，不重复重构已经完成的功能。

协作分支合并和引擎升级应各自留出测试，不与普通内容调整混成一次难以回滚的提交。

## 9. 每次开工前的交接流程

1. 阅读本文的当前状态、设计约定、待办和最新记录，再读本次涉及模块的说明。
2. 执行 `git status --short`、`git branch --show-current`、`git log -5 --oneline`；确认在用户指定分支，识别他人未提交改动。
3. 获取远端并检查差异；工作区干净时再 `git pull --ff-only`。若有未提交工作或分支分叉，先保留并处理，不能 `reset --hard` 覆盖。
4. 核对内容文件的实际值、最近功能提交和测试结果；本次用户指令优先于历史聊天和文档。
5. 把本次目标、范围、基线和预计验证记到下方工作记录；开始实现。缺少用户决策的部分标明待定，先做不依赖它的工作。

新本地助手可使用以下开场提示：

> 先阅读根目录AGENTS.md和HANDOFF.md，检查当前分支、工作区及远端差异。默认在Metro-function继续，保留协作者的素材和内容修改。根据本文识别已完成系统，不重放旧需求。完成本次要求后做相应验证、更新交接状态与相关操作说明，再按用户的提交/推送授权处理，并报告实际结果。

## 10. 每次收工后的维护流程

1. 更新本文“当前状态”：实际完成到哪、当前分支、是否有未提交内容、是否存在阻塞和下一步。
2. 新规则写入“设计约定”；被新需求替代的说明直接改正，不能仅在末尾追加一段矛盾描述。
3. 记录验证命令、结果、输出位置和未测试内容；失败也记录。依赖/操作变动同步维护对应README。
4. `git diff --check`，检查变更范围；不提交正式存档、本机路径、令牌、虚拟环境、结果缓存或无关用户改动。
5. 默认把改动留在工作区。只有用户当次明确要求才提交或推送至指定分支；若推送，核验结果并如实报告。
6. 最终交接说明应包含实现结果、验证、遗留事项、提交及分支；纯文档也要明确没有重跑游戏测试。

代码提交与维护日志可以同次提交。记录本次提交号时，可在交接回复里给出准确哈希；本文中的“最近功能提交”记录功能基线，不要求文档引用自身尚未产生的哈希。

### 后续每次工作的记录模板

```text
日期（北京时间）：
任务与范围：
分支 / 开始基线：
已完成：
关键决策与被替代的旧约定：
验证命令 / 结果 / 日志：
未验证或仍有风险的部分：
遗留与下一步（无则写无）：
收工状态 / 提交及推送情况：
```

## 11. 最近交接记录

### 2026-12-11：确认发布美术协作改动

- 用户已审阅文件清理、HUD 遮挡修复及新版街景出站，授权提交至 `metro-art-ui-v2` 并合入 `Metro-art`。
- 两个美术分支按现有提交历史快进，`main` 不在发布范围内。源分支提交和发布后的分支指向以 Git 记录为准。

### 2026-12-11：正常出站统一使用原生街景

- 任务与基线：继续在本地 `metro-art-ui-v2` 的待审改动上工作，取消「原街道出发」及未配置站点的旧版回退。
- 已完成：正常整备和确认出发只接受登记了原生站口的站点。其他站点显示提示并禁用按钮，出发函数也会在收费前校验。原生出站直接读取当前位置的辐射等级和原生站口，不依赖旧地图 JSON。历史地图留给独立内容编辑器预览，本轮不迁移。
- 验证：Godot 4.7.2 九组专项回归通过。原生街道 40 项在无头和 Windows 图形模式均通过，覆盖五站出站与撤离、整备点击、未配置站点不能出发且不收费。独立内容编辑器 20 项在隔离工程预导入一次字体后通过，含 JSON 地图预览和运行验证；全新副本首次导入会报告字体缓存尚未生成。日志见 [本轮本地结果](test/results/ui-v2-native-only-20261211)。
- 收工状态：变更留在本地，未提交、推送或合并。

### 2026-12-11：探索小地图遮挡修复与多窗口验收

- 任务与基线：沿用本地 `metro-art-ui-v2` 中与远端 `781a1d3` 相同的文件树和上一轮未提交清理。
- 已完成：把旧街道小地图下移到设置按钮下方，二者垂直间隔 13 个逻辑像素。原生街道复用顶部位置并保留自身高度。补充 HUD 回归断言，更新游戏 README 的 HUD 位置。
- 验证：Godot 4.7.2 的 Windows 图形模式下，新旧街道在 1920×1080、3840×2160 和 1600×1000 窗口均通过 HUD 边界、设置开关、背包开关和装备栏口袋的窗口坐标点击检查。16:10 保持 1600×900 游戏画面，上下各 50 像素黑边；截图按实测偏移补齐黑边。专项 `exploration_hud` 36/36、`authored_streets` 38/38、`exploration_systems` 35/35、`settings_input` 14/14。截图和日志见 [本轮本地结果](test/results/ui-v2-hud-20261211)。
- 遗留与收工：4K 使用 3840×2160 Windows 窗口渲染，物理 4K 显示器上全屏显示未测。改动留在本地，未提交、推送或合并。

### 2026-12-11：UI 协作分支清理与 Windows 交互检查

- 任务与基线：本地 `metro-art-ui-v2` 的 `200306a` 与远端 `781a1d3` 文件树相同。本轮清理 ZIP 带入的文件，测试车厢、整备、探索和储物。
- 已完成：移除并忽略 `Game/active-save.json`，恢复 `Metro-art` 的两份旧存档归档与 Linux 测试器脚本的 `100755` 权限。两个 Godot 启动器优先使用 `GODOT_EXE`，其次从 PATH 查找，使用方法同步到游戏 README。
- 验证：Godot 4.7.2 资源导入与 12 组专项回归通过。用例覆盖车厢、家具、装修、整备、探索 HUD、探索交互、原生街道、装备储物、装修暂存、存档和交易。两个 CMD 的环境变量和 PATH 查找均通过，测试副本在启动前记录解析结果。Windows 图形模式以 1280×720 视口注入鼠标和键盘事件，点测单节车厢、整备、两种街道入口、背包、柜子拾取和关闭。日志和六张截图见 [本轮本地结果](test/results/ui-v2-review-20261211-011553)。
- 待审阅：实测旧街道小地图覆盖设置按钮 88×28 个逻辑像素，按钮仍可点击。真实 4K 和非 16:9 比例未验收，本次保留游戏代码供审阅。
- 收工状态：改动留在本地，归档和脚本权限记录在索引中。未提交、推送或合并。

### 2026-11-30：五站场景同步到美术分支

- 发布目标为 GitHub 的 `Metro-art`，本轮提交包含可编辑车厢、街道及站口副本、地库交互和相关素材。提交包含当前保存的场景位置与内容配置，个人试玩存档和本机编辑器配置仍保存在本地。
- 以远端 `main` 的 `58a949e` 为基础制作提交。同步前确认远端 `Metro-art` 可以快进，发布记录以 Git 提交为准。

### 2026-11-30：复制街道 1 到五站的出站场景

- 以当前保存的 `street_1.tscn` 为模板，保留邮电新村的原场景，复制四平路、同济大学、五角场和四川北路的独立场景。文件名与站点见 [Godot 街道搭建](Game/README.md#在-godot-搭建街道)。
- 四份新场景绑定各自站口并登记到 `street_district.tres`。复制品各自使用独立的小地图坐标，东口作为预留节点。原街道 2 的四平路撤离口保留，四平路正常出发进入新复制场景。
- 验证：按正常整备按钮出发并从对应站口撤离，覆盖四个复制场景及邮电新村原场景。测试结果在 `test/results/native-streets/five-stations.log`。
- 改动留在本地 `Metro-function`，未提交、未推送。

### 2026-11-30：开放地库实例的判定区编辑

- `street_1.tscn` 已为地库、地面入口和地库内的汽车、拾取物及出口启用可编辑子节点。`garage.tscn` 内也启用了部件子节点编辑。多个可交互部件重叠时按各自判定区的中心确定最近目标。
- 保留用户在街道 1 挪过的饮用水、出口和出口标记。复核编辑器的旧场景缓存，保留正在编辑的其他标签。
- 验证：隔离测试副本移动出口的 `Interaction` 后，保存并重读场景得到新坐标，记录在 `test/results/native-streets/garage-editable-probe.log`。原生街道专项覆盖移开后旧位置失效、新位置生效。
- 改动留在工作区，未提交、未推送。

### 2026-11-30：地库并入街道大地图

- 地库以 `street_1.tscn` 的 `Middle/地库` 实例布置在 PSD 的原位置。地面入口用节点路径链接，进出时只在同一张街道里更换玩家活动范围和镜头目标，原街的可见性、小地图及拾取记录保持一致。地库内暂停辐射计时，返回地面重新计时。
- 废弃汽车、储物柜和 NPC 对话统一通过探索场景的 `InteractionLayer` 显示。实机核对地面、地库、废弃汽车面板五行和关闭按钮、返回同一条街，见 `test/results/native-streets/garage-inline-visual.log` 和对应截图。
- 状态：留在本地 `Metro-function` 工作区，未提交、未推送。

### 2026-11-30：默认启动接入分层场景

- 范围：单节车厢的启动与弹窗背景、车门整备、出站场景选择。已配置的站口从街道场景读取；未配置原生站口的站点沿用共享地图入口，多节车厢使用原车厢。
- 验证：从主菜单读取隔离测试存档，点击 PSD 车门和正常的「确认出发」按钮，实机画面确认加载分层车厢及邮电新村原生街道。日志与截图见 `test/results/native-streets/default-launch.log` 和 `default-*.png`。原生街道、Home、交易、家具交互、整备和装修面板专项通过。
- 状态：改动留在本地 `Metro-function` 工作区，未提交、未推送。

### 2026-11-30：Godot 原生街道和分层车厢

- 基线：同步远程 `main` 到 `58a949e`，在 `Metro-function` 实现并把修改留在工作区。
- 工作入口：`Game/scenes/exploration/authored/`。三条街道由 `street_district.tres` 登记，以场景 UID 或自定义 ID 标识，跨街切换点按编号成对匹配。独立的整备按钮进入示例街道。
- 实现：导出两份 PSD 中启用的素材图层，布置原生节点和可复用部件。室内剖面和地库可编辑，地库暂停计时，出去时恢复完整计时。镜头范围、响应曲线和视差由街道检视器设置。原生单节车厢支持拖动和方向键平移。线路可按 Inspector 配置停运。
- 画面检查：Godot 实际渲染检查车厢、街道、剖面和地库。探索底色为纯白，原生街道使用 PSD 路面原色及「玩家」图层。远景绘在探索底板上方，交互提示和体力 HUD 在街道美术上方。截图在 `test/results/native-streets/`。
- 回归：`test/results/20261130T130506Z-9e024597/summary.json` 的 27 组中 26 组通过。Windows 原生测试器在隔离编辑器启动阶段超时。
- 后续：补齐正式街区与站点绑定。线路图画面、标记和标签沿用现有线路图和内容编辑器，停运状态本轮已接入 Godot 资源。

### 2026-11-30：共享探索地图和页面场景

- 任务与范围：地图与站点封装、探索出入、共享地图编辑以及重要页面的 Godot 场景入口。
- 分支 / 开始基线：`Metro-function` / `88b28ef`。
- 已完成：74 个线路站点连接同一地表，站点节点携带地图图标坐标、出入口、辐射和顾客引用。跨站撤离沿用原车电结算。新增 `cabin_page.tscn`、`network_page.tscn`，复用已有主菜单、设置、探索和整备场景。
- 关键决策：以邮电新村现用地图为共享底图，原有三个入口坐标保留，新增入口使用可在内容编辑器里调整的初始布局。旧独立关卡文件保留。
- 验证：运行 `test/tools/run_tests.py --godot <Godot 4.7.2>`，26 组中 25 组通过。见 `test/results/20261129T192750Z-19beb73f/summary.json`。随后复跑 `test_exploration_hud.gd`，32 项通过。74 个出入口通过名称、唯一坐标和街道边界检查。
- 未验证或仍有风险的部分：Windows 原生测试器首次因连接文件写入被拒绝而失败。单独重试时运行时数据编辑通过，插件启动断言仍失败。站口密度、旧关卡内容迁入及 Godot 编辑器的人工视觉检查仍待验收。
- 遗留与下一步：根据共享街区的实际游玩体验校正站口分布，择需迁入历史关卡内容。
- 收工状态 / 提交及推送情况：提交和远端状态以本次工作结束时的 Git 核对为准。

### 2026-11-30：建立本地工作区交接入口

- 任务：整理项目目标、当前进度、本地启动方式和长期交接维护流程；只改文档。
- 分支/基线：`Metro-function` / `ecbcb8d`；核对远端main和function一致，art/content仍为 `7f82d22`。
- 完成：建立本文与根目录AGENTS.md，在README增加入口并纠正保存按钮位置说明。
- 验证：核对实际目录、引擎配置、依赖、CMD、插件、内容统计、存档路径与历史验证结果；本次进行文档链接和Git差异检查。
- 未验证：本地Windows/macOS环境、当前提交的Windows EXE、全量正式玩法及主观美术/声音；未重新运行游戏回归。
- 下一步：在本地克隆 `Metro-function`，重建Python环境，按第7节完成首次本地验收，再接受新的功能任务。
- 收工：文档随本次提交推送到 `Metro-function`；准确提交号见本次交接回复及Git日志。若远端推送未成功，必须在此改为实际阻塞状态。
