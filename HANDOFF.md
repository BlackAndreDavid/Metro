# 终末地铁：项目交接与持续工作记录

> 每次开工先读本文；每次收工更新“当前状态”“验证记录”“待办”和“最近交接记录”。本文与源码一起版本管理，供本地开发者及后续 AI 助手交接。
>
> 最近维护：2026-11-30（北京时间）。五个已登记的站点均有可从整备页进入的原生街道场景。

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
| 地图与探索 | 独立线路图；74 个线路站点经各自出入口进入同一地表地图。支持不等长街道、建筑楼层、物资点、柜子、NPC 和跨站撤离 |
| 原生街道试玩 | 独立整备入口加载 Godot 场景制作的三条示例街道，复用现有随身物资、探索时间和撤离流程；详细操作见 [Godot 街道搭建](Game/README.md#在-godot-搭建街道) |
| 探索生存 | 体力与跑步、脚步声、视觉/噪声警觉、敌人类和变异老鼠、扑击扣时与减速、照明和拾取、时间条、背包展开及单件主动道具 |
| 内容编辑器 | 独立 Qt WebEngine 窗口，内部复用 HTML/JS 和本机服务；线路/贴图层、顾客/剧情、物品、家具、建筑、怪物、站点关卡；按编辑项保存、红/绿按钮、离开未保存提示 |
| Godot 接入 | 内容编辑器与测试器均有项目插件启动入口、解释器自动查找、双向路径登记、单实例和本机连接校验 |
| 测试器 | 独立 Qt Widgets 窗口，列出/修改已有数值和布尔值、生成物品、启动测试游戏、隔离测试存档；不是任意脚本执行器 |
| 美术工具 | 风格提示词、2～3候选、筛选、区域中位色/像素块多数色精简、裁剪和 Aseprite 导出；最终视觉和动画连续性仍需人工检查 |
| 打包 | 提供 PyInstaller 脚本和 Windows Actions 工作流；不能把 Linux 验证等同于当前提交的 Windows EXE 已验收 |

共享地表定义以 `Game/content/registry.json` 的 `shared_map` 为准。目前沿用邮电新村现有街区，保留该街区原有三个站口，其他站口采用初始布局。历史独立关卡可作为后续内容迁移参考。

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
2. **复核启动器可迁移性。** 两个Game CMD仍有历史引擎地址；如用户需要，再统一自动探测，保留已有使用方式。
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
