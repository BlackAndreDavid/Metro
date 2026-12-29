# 测试与结果

用例、检查工具和结果统一在本目录，与 Game 工程分离。以下命令从仓库根目录执行。

## 医院委托与刷新

[第三锅验收记录](../Game/HOSPITAL_RECOVERY.md#第三锅复测)包含触发点、检查项目与本机截图位置。脚本从已具备委托前置条件的车厢开始，进入 H06 使用原联系人界面。用正常选择完成面谈、入包、撤离、交付、领奖、休息、回访和结尾。回访后先检查车厢操作，点击安装按钮，使用真实角色距离和 E 键事件验证结尾，继续后检查原闲聊轮次。测试用的临时存档写入 `user://content_preview`。单独运行可用下列命令。

~~~powershell
& $env:GODOT_EXE --headless --path Game --script (Resolve-Path test/cases/test_xinhua.gd).Path -- --ordered --forget --delayed
~~~

把末尾参数换成 `--ordered` 可逐句走常规线。`--ordered --fast --install --menu` 测立绘跳过、提前安装和确认返回主菜单。`--early --install` 测异站暂存。`--same` 测满包和同站领取。`--visit` 只逛不拿。`--early --solo` 验证安装后没有假提示，随后去同济大学地库接人、取名并主动交谈。`--ordered --late-reward` 回访后再补领。设置 `METRO_XH_ROUTE=direct` 按实际步速直达。截图时移除 `--headless` 并将 `METRO_CAPTURE_DIR` 设为已有的空测试目录。


统一入口包含 `test_xinhua.gd` 的提前取药和 `--ordered` 两条路线，以及药品、刷新、编辑器三组用例。测试说明和单独运行命令见[医院委托交接](../Game/HOSPITAL_RECOVERY.md)。编辑器测试只把场景副本写入测试用户目录。

## 依赖与统一入口

需要 **Python 3.10+、Pillow、PySide6、Godot 4.7.2**。独立窗口接入测试需先安装 `tools/editors/requirements-desktop.txt`。美术工具和编辑器共用 Pillow，但各自保留 requirements 文件，便于独立安装。

```sh
python -m pip install -r tools/art/requirements.txt
python test/tools/run_tests.py --godot /path/to/Godot_v4.7.2-stable_linux.x86_64
```

Windows 示例：

```powershell
python test/tools/run_tests.py --godot "C:\Godot\Godot_v4.7.2-stable_win64.exe"
```

也可设置 `GODOT_EXE`；未指定时查找 PATH 中的 godot。运行工具可从其他工作目录调用，会自动定位工程。成功退出0，失败或超时返回非零。导入失败时跳过依赖步骤，汇总仍判失败。

## 用例与工具

统一入口的检查清单和执行顺序见 [run_tests.py](tools/run_tests.py)。下表也列出可单独运行的测试与图形检查。

| 用例 | 覆盖内容 |
| --- | --- |
| `cases/test_state.gd`、`test_menu_flow.gd` | 经济、许可证、存档、主菜单与三栏位；状态检查由菜单用例加载 |
| `cases/test_cabin_smoke.gd`、`test_home_flow.gd` | 规则页、Home 初始化、视角、电脑、设置与地表流程 |
| `cases/test_cabin_player.gd`、`test_carriage_ui.gd` | 人物移动、车厢热点、固定交互和无装修入口 |
| `cases/test_cabin_transfer.gd`、`test_save_management.gd` | 储物转移、旧家具物品迁移与重存 |
| `cases/test_story_dialogue.gd`、`test_story_lesson.gd` | 钼钼交谈、右侧立绘、开场带教与线路限制 |
| [cases/test_story_news.gd](cases/test_story_news.gd) | 30 天行情与横幅顺序、读档，同济地库邀请后同趟捡纸币、撤离与救援、入住后再拾取、同济废墟、复旦办公楼挂图及通话排队、任务显示 |
| [cases/test_emergency_charging.gd](cases/test_emergency_charging.gd) | 线路差额、应急双倍价、取消与欠费、存读档、停电日、站内充电和手电筒电池 |
| `cases/test_commerce_flow.gd`、`test_item_sheet.gd` | 站点买卖、物品表定价、网格原图与占格核验、拖拽、结算与返回 |
| `cases/test_art_tools.py` | 区域中位数、像素块多数色、动画帧对齐、筛选和文生图离线契约 |
| `cases/test_editor_authoring.gd`、`test_network_runtime.gd` | 编辑器内容、停运配置与线路图 |
| `cases/test_authored_streets.gd`、`test_metro_1220.gd` | 正式街景、可操作角色与项目界面 |
| `cases/test_connected_district.gd` | 从四平路步行，按 E 正反走过全部出口，检查完整小地图、当前格、背包、倒计时及返回起点 |
| `cases/test_yangpu_lighting.gd` | 八站主楼、小店和地库进出，检查灰调与原色切换、光向、天气、灯组和手电状态。视觉效果需再用图形渲染器查看 |
| `cases/test_temp_art.py` | 51份Aseprite的全部帧与运行PNG逐像素一致 |
| `tools/check_content_catalogs_browser.py` | 新目录增删/恢复、素材选择、加权柜子、偏移起点、怪物拖放与实例编辑 |
| `tools/capture_exploration.gd` | 可选角色/老鼠/体力、柜子描边及内容窗口渲染截图 |
| `tools/run_tests.py` | 统一运行、隔离环境、超时控制及结果汇总 |
| `tools/check_editors_browser.py` | 可选真实浏览器的卡片/地图/对话编辑流程 |
| `tools/capture_home.gd`、`capture_content_story.gd` | 可选车厢、固定储物、站点交易和钼钼剧情截图 |

按钮回归通过视口注入鼠标事件，验证真实 GUI 命中。原生商品拖放也使用真实输入路径。Godot AI 插件测试框架位于 `Game/addons/godot_ai/testing/`，状态用例依赖它；不移动第三方实现。

## 结果位置

每次运行创建独立的 `results/<UTC时间-唯一编号>/`，包含：

- `summary.json`：步骤、退出码、通过状态与日志路径。
- 各组 `.log`，例如 import.log、commerce_flow.log、content_editors.log。
- 隔离内容检查日志：editor_content_import.log、editor_level_preview.log、editor_content_runtime.log。
- 测试生成的存档、配置和缓存。

运行器注入 `METRO_TEST_ROOT` 与 `METRO_TEST_RESULTS`，隔离配置、用户数据和存档。直接运行 GDScript 用例需自行提供这些变量，推荐使用统一入口。结果目录不提交 Git，不需要时可以删除；Windows 启动日志另在 `results/logs/`。

## 浏览器交互检查

`tools/check_editors_browser.py` 与部分旧浏览器脚本仍依赖历史界面。当前站点读写检查见下方「编辑器与旧功能」。

## 可选图形捕获

需要图形驱动和可渲染的显示环境。设置 `METRO_TEST_RESULTS`，下面以 Linux 的 X11 为例。

```sh
Godot --display-driver x11 --rendering-method gl_compatibility --audio-driver Dummy --path Game --script /absolute/path/to/test/tools/capture_home.gd -- --save-file=/path/to/test/results/visual/capture_save.json
```

`capture_content_story.gd` 用相同方式运行，输出开场随行字幕、靠近钼钼和立绘交谈三张截图。两个脚本都使用独立的预览存档。

新增目录的真实鼠标检查：`python test/tools/check_content_catalogs_browser.py`。同样使用隔离项目，截图输出至 `results/catalog-ui/`。

`test_settings_input.gd` 检查全局中文字体、设置按钮、探索 Esc 的取消顺序与暂停计时，用实际鼠标事件连点整备返回、出发和撤离确认。`test_exploration_hud.gd` 使用四平路树下铜线检查室外拾取。模拟点击切页按钮后应等待一帧再检查新页面。

验证首次导入时，在没有 `Game/.godot` 的独立副本中直接运行统一入口。`check_tester.py` 也会对独立副本按原项目配置导入一次。全局主题在资源扫描前只加载样式，游戏启动时由 `UiAssetCache` 设置常规体和按钮粗体。

`cases/test_network_runtime.gd` 验证 JSON 地图读取、原有路线、修改连接、折点与环线及贴图加载。

`python test/tools/check_godot_editor_bridge.py` 在隔离 Godot 工程中测试真实启动按钮、自动启动偏好、独立 Qt 窗口、浏览器先启动与 Godot 先启动的双向路径关联、项目环境自动查找与路径栏自动填充、失效覆盖路径恢复和缓存保存、非法服务地址拦截、重复唤起、禁用插件时保留程序，以及窗口关闭后的清理。测试驱动为 `tools/desktop_plugin_driver.gd`。该检查也纳入统一入口。

`tools/check_desktop_editor.py` 包含旧顾客页面的操作，仅供追溯历史版本。


`cases/test_geometry_contract.gd` 验证不规则占位的空洞利用、旋转镜像、存档重叠检查、手动贴图绑定、楼层高度，以及直线/弧线随机生成与同日稳定性，已纳入统一入口。目录浏览器测试包含框选增删格子、贴图拖动缩放旋转、楼层增减、物理/贴图层切换和弧线控制点拖动，截图保存在 `results/catalog-ui/`。

存档维护检查 `test_save_management.gd` 验证确认/取消、修复备份、无损重排、缺失定义/空间不足/核心数据异常时停止，以及删除隔离。

`tools/check_tester.py` 启动真实原生 Qt 窗口和隔离 Godot 游戏，验证双向登记、插件启动、数值/向量修改、物品生成、正式存档不变、鉴权和单实例退出。`check_packaged_tools.py` 由目标平台打包工作流运行，验证实际生成的程序。

## 编辑器与旧功能

`tools/check_street_editor_desktop.py` 在 Qt 窗口验证正式街区的读取、灰调预览、保存和切站，检查 Ctrl+Z、Ctrl+Y、Ctrl+Shift+Z、拖动合并、物品占格、对话与地图编辑撤销。设置 `METRO_EDITOR_TEST_GAME` 指向隔离的 Game 副本，同时配置 `METRO_GODOT` 和 `METRO_TEST_RESULTS`。测试从左侧物品栏把物资拖到四平路街道、店内、地库，检查取消、缩放、重复放置、移动、撤销和一次保存重读，同时覆盖原有的手动添加流程。还会检查四川北路和邮电新村的封站限制，修改副本中抚顺路的到达点和江浦路的贴图、饱和度。请勿指向正式工程。

同一桌面测试设置 `METRO_TEST_STREET_GRAPH=1` 可额外检查「街区总图」的两个入口、换位和撤销、点空格建普通街区、保存重开、手动连路、补放站口和关闭保护。使用初始 10 街区的独立副本，街道 2、3 不应出现在总图。测试后可对这份副本运行 `cases/test_connected_district.gd`，检查新增街区能否往返。

`tools/check_street_graph.py` 通过 `METRO_GRAPH_TEST_GAME` 指定另一份已导入的 Game 副本，同时设置 `METRO_GODOT` 和 `METRO_TEST_RESULTS`。覆盖从黄兴路新增关卡、拒绝重复连接、修改两端、运行回程和删除配对。地图写入测试各用一份干净副本。

装修和顾客订单的原回归资料见[废案归档](../docs/archive/README.md)。旧浏览器脚本中依赖顾客、家具或格子关卡的步骤不适用于当前编辑器。

## 固定储物与整备

`cases/test_preparation.gd` 验证工具专用槽、汽修等级与扳手双重条件、旧档占格迁移、预备仓库和车门交互、仓库与背包双向原生鼠标拖放、主动位从仓库/背包装卸、原位刷新和背包容量不足时的原子回滚。

使用图形显示运行 `test_preparation.gd` 时会输出 `departure-equipment.png`，并比较物品目录刷新前后的格子像素，防止原位UI中的纹理变白。

`cases/test_equipment_storage.gd` 覆盖空白画布不占格、负锚点保存、拖拽抓取偏移、出发无损整理、四装备位置、大小背包切换、无背包无储物页、单件主动位及口袋、20版保存与旧版迁移、悬挂点实际安装位置、家具提示层级。图形模式额外用不透明高层遮挡物验证提示文字仍显示；截图在 `results/equipment-storage/`。家具编辑器浏览器回归验证锚点拖动、旋转缩放后保存及非法多点数据拒绝。
