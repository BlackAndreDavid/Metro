# 工程结构与调整指南

跨模块接手、数据来源与验收路径见[项目开发手册](../docs/DEVELOPMENT.md)。本文说明模块职责和代码调整位置。玩法见 [游戏 README](README.md)，内容编辑操作统一见 [编辑器 README](../tools/editors/README.md)，探索的完整事件流见 [探索架构](EXPLORATION_ARCHITECTURE.md)。以下资源路径相对于 Game，即 Godot 的 `res://`。

管制物品由 `items.json` 配对实体凭证。`cabin_state.gd` 负责物品和存档，实际返站时经 `_finish_return()` 统一结算。`core/medicine_recovery.gd` 与 `exploration/loot_refresh.gd` 是无独立存档的规则函数。见[任务、来源键和检查站接口](HOSPITAL_RECOVERY.md)。

## 文件结构

```text
Game/
├─ project.godot                 工程、自动加载及主场景设置
├─ export_presets.cfg            导出设置，包含 content JSON
├─ scenes/
│  ├─ ui/                       主菜单、三栏位存档、设置
│  ├─ game/                     Home、车厢分层、整备、探索、早期原型
│  ├─ map/                      独立线路图与新闻场景
│  ├─ commerce/                 站点交易
│  ├─ exploration/authored/     正式街区、车厢与可复用场景
│  └─ items/                    高亮场景
├─ scripts/                     下表中的控制器与规则
├─ content/                     物品、站点、地图、剧情和对白布局
├─ resources/                   物品与拾取提示资源
├─ assets/
│  ├─ source/                   Aseprite 源图与生成记录
│  ├─ textures/                 运行时贴图
│  ├─ audio/                    音乐、环境声与交互音效
│  ├─ shaders/                  描边及地表照明
│  └─ icons/                    图标
├─ addons/metro_tester/         测试器与游戏连接
├─ addons/godot_ai/             第三方插件，保留内部依赖
├─ addons/metro_content_editor/ 独立桌面编辑器启动器（可选自动启动）
└─ saves/legacy_demo/           旧调试存档归档
```

`assets/source/.gdignore` 阻止源文件自动导入；运行时使用 textures。`.uid` 和 `.import` 是资源标识/导入配置，不作为重复文件删除。`.godot/` 是可重新生成的本机缓存。

## 脚本职责

| 文件或模块 | 职责 |
| --- | --- |
| `core/game_session.gd` | 自动加载会话、三个存档栏位、命名基地与旧单存档入口 |
| `ui/main_menu.gd`、`ui/save_select.gd`、`ui/settings_panel.gd` | 主菜单、存档 UI、音量与全屏设置 |
| `home.gd` | 共享状态、Home 页面调度、探索协调、背包/装备界面 |
| `cabin_state.gd` | 车厢经济、生存、物品、固定储物、探索与存档规则 |
| `cabin_map.gd`、`cabin_markets.gd` | 地铁路线、站点设施、供需和报价 |
| `ui/ui_builder.gd` | 动态界面通用控件与样式 |
| `ui/home_backdrop.gd` | 背景/车厢分层、固定热点、视角拖动与回中 |
| `ui/authored_cabin.gd`、`ui/cabin_player.gd` | 单节车厢镜头和热点、便装人物恒速移动、碰撞和帧动画 |
| `items/item_catalog.gd` | 读取物品 JSON，叠加物品表可覆盖字段并生成运行时定义，供背包和交易使用 |
| `exploration/player_motion.gd`、`enemy.gd` | 体力/跑步/噪声与敌人行为、警觉、扑击 |
| `exploration/loot_table.gd`、`container_panel.gd` | 建筑加权物资与柜子领取窗口 |
| `items/item_definition.gd` | 物品 ID、尺寸、贴图与储物属性 |
| `items/highlightable_item.gd` | 透明像素命中、描边与操作提示 |
| `cargo_grid.gd` | 背包/柜子网格、拖放、旋转与选中预览 |
| `map/metro_map.gd` | 新闻、线路图、目的地详情、站点查询和行车 |
| `commerce/trade.gd` | 站点货架、储物柜、买卖托盘与按铃结算 |
| `commerce/shop_drag_item.gd`、`shop_tray_drop.gd` | 商品拖放与托盘接收 |
| `dialogue/director.gd`、`story_conditions.gd` | 剧情触发、条件、进度及演出调度 |
| `ui/dialogue_view.gd`、`ui/momo_spot.gd` | 演出布局、车厢钼钼高亮与交谈 |
| `content/network_catalog.gd` | 双层线路图 JSON 的运行时读取与坐标转换 |
| `content/preview_dialogue.gd`、`preview_level.gd` | 编辑器独立预览 |
| `exploration/authored_surface.gd`、`street_district.gd` | 正式街景、站点与街区关联 |
| `ui/prepare_page.gd`、`ui/exploration_hud_overlay.gd` | 单节车厢整备页与正式探索 HUD，共用 `ui/equipment_layout.gd` |
| `ui/exploration_setup.gd`、`exploration.gd` | 兼容整备页与探索场景接线 |
| `core/quest_system.gd`、`ui/quest_toast.gd` | 根据共享状态计算任务并显示进度提示 |
| `surface_block.gd`、`surface_minimap.gd` | 街区世界、交互/绘制和拓扑小地图 |
| `auto_repair.gd` | 汽修培训等级、费用和可拆零件 |
| `main.gd`、`world.gd`、`player.gd`、`state.gd` | 早期横版原型；state 仍是 cabin_state 的基类 |

## 场景与共享状态

```mermaid
flowchart TD
	Menu[main_menu.tscn] --> Saves[save_select.tscn]
	Saves --> Home[home.tscn]
	Home --> Trade[commerce/trade.tscn]
	Home --> Gear[单节车厢 prepare_page.gd]
	Home --> Legacy[兼容页 exploration_setup.tscn]
	Gear --> Explore[已登记站口的正式探索场景]
	Legacy --> Explore
	Explore -->|撤离或超时| Home
	Home <--> Map[metro_map.tscn]
```

Home 共享一个 `cabin_state` 对象，负责切换交易、整备和探索页面。线路图与 Home 同级，打开时暂停来源场景，返回时恢复。

单节车厢的设置入口由 `CabinArtwork` 下的 `SettingsBtn` 触发。立绘演出期间隐藏设置入口，界面显示由 `Home.set_story_settings_hidden()` 统一控制。

设置面板为 `scenes/ui/settings_panel.tscn`，使用 CanvasLayer 遮罩拦截下方点击。音量、全屏立即写入 `user://settings.cfg`；游戏内设置暂停移动、耗电和计时，关闭时补偿真实经过时间。

## 电脑、新闻与线路图

单节车厢的左侧 LED 在 `ui/authored_cabin.gd` 中读取 `state.news()` 并滚动显示。电脑桌面 `ui/pasocol_desktop.gd` 通过 Home 打开导航，通讯选择交给剧情导演。地图控制器另有 `show_news()`，调整车厢新闻先查 LED 的调用链。

| 调整内容 | 位置 |
| --- | --- |
| 地图视图、热区和站点选择 | `map/metro_map.gd` 的 `show_map()` 连接 `MapViewport/RailMap`，`map/psd_rail_map.gd` 读取 `content/metro_psd_layout.json` |
| 站内报价与站点详情 | `refresh_station_details()`、`_populate_market_rows()` 和 `_info_panel()` |
| 目的地与行车 | `select_station()`、`travel()`，再由 `cabin_state.gd` 的 `travel_to()` 校验和结算 |
| 站点设施与供需 | `cabin_markets.gd` |
| 线路连接、可达性与情报 | `content/network_map.json` 记录行车连接，`cabin_map.gd` 读取网络与停运配置 |

## 车厢与固定交互

单节主界面用 `cabin_artwork.tscn` 的 `ViewportContainer/Viewport/Root3840/CarriageWorld/PlayerLayer/Player`，多节总览用下方的 `Carriage/Player`。两个实例共用 `pieces/cabin_player.tscn`。移动在父节点坐标系内计算，按碰撞框外缘限制左右范围，转换到全局坐标执行物理碰撞。镜头只移动场景层，HUD 保持固定。Home 切页时在内存中保留站位、朝向及镜头，新游戏清空，不改变存档格式。

`player_casual_atlas.png` 直接使用 `player_walk_v5.spine` 原版动画，15 列 × 7 行，每格 264 × 552。帧序为待机 48 帧（15 fps）、起步 12 帧、走路 30 帧、停步 15 帧（后三段 30 fps）。四段共用同一导出边界，324 × 680 的原帧缩至 248 × 520 后统一放在格内 (1, 8)，保留 V5 的双脚轨迹。待机及起步接地时左鞋底在第 508 行（从 0 开始）。

钼钼位于同层的 `PlayerLayer/Momo`，靠近时高亮，交谈时由剧情系统切换到立绘。角色位置与贴图比例的调整方法见[车厢对话](DIALOGUE.md)。

车厢中的电脑、储物柜、车门和床为固定交互点。物品可在背包、固定储物柜和预备仓库之间转移。旧装修和顾客订单的相关资料见[废案归档](../docs/archive/README.md)。

`highlightable_item.gd` 使用透明像素命中，`assets/shaders/item_outline.gdshader` 用八方向 alpha 膨胀生成白描边，并补两像素纹理边距。功能提示仅由该模块显示，原生 tooltip_text 留空。

源图在 source，运行图在 textures；Window与Rail导出时裁去空白，位置及绑定保留裁剪偏移。导出、裁剪和生成操作统一见 [工具索引](../tools/README.md)。背景拖动上限为视口10%，回中速度320逻辑像素/秒；多车厢回到松手时最靠近视口中心的一节，距离相同保持原焦点。

多节车厢的数量、行车耗电和日结耗电由 `cabin_state.gd` 管理。

## 站点交易与内容数据

`commerce/trade.tscn` 读取当前站点的供需与价格。拖放只更新买卖托盘，`preview_container_trade()` 预览价格和储物空间，按铃后 `commit_container_trade()` 重新校验并结算。买入物品进入固定储物柜。角色对话由剧情事件触发，独立于交易。

| 数据文件 | 职责 |
| --- | --- |
| `content/items.json`、`enemies.json` | 物品定义及怪物素材/碰撞/行动/警觉/攻击参数 |
| `content/dialogue.json`、`dialogue_layout.json` | 角色、剧情节点、触发条件和游戏与编辑器共用的布局 |
| `content/stations.json` | 内容编辑器可选的地铁站列表 |
| `content/line_availability.tres` | 地图与寻路共用的停运线路 |
| `scenes/exploration/authored/street_district.tres` | 正式街区与站点场景登记 |

编辑器直接读写登记的 Godot 街景。操作方法见[编辑器说明](../tools/editors/README.md)。

## 存档与验证

当前存档为第 23 版。旧档先校验物品坐标，必要时按原扳手、钢板和大背包尺寸校验，再按新尺寸重排。旧口袋和原装备栏中的物品优先进入对应槽位，放不下时转入储物柜、背包或预备仓库。原预备仓库的手电优先转入储物柜，老存档的独立电量随已装备手电保存或还原为一节实体电池。读取旧档时，`restore_legacy_storage()` 依次尝试将旧家具中的每件物品放入预备仓库、储物柜、背包。无法完整安放时加载失败。新存档保留固定容器、装备和剧情进度，去掉旧家具布局、家具容器和顾客订单记录。

存档和设置路径见[游戏说明](README.md#存档与设置)，验证方法见[测试说明](../test/README.md)。

行车网络与正式界面布局分别维护。重新打开地图时 `Rail.reload_network()` 刷新行车数据。移动站点热区不会修改线路连接，地表步行出口使用正式街景中的连接 ID。

`addons/metro_content_editor/plugin.gd` 只调用 Godot 自带的启动、项目偏好、HTTP 和资源刷新接口；`project_link.gd` 负责发现编辑器位置。独立程序入口为 `tools/editors/desktop.py`，Qt 提供原生窗口、菜单、文件选择、关闭确认和单实例锁，完整编辑界面及业务校验复用现有文件。双向路径集中由 `server.register_project()` 保存；不维护第二套 Godot 原生编辑 UI。

Home 切换到其他页面时，背景车厢位于整备等页面 UI 下方。正式探索不包含 Home 背景。

单车厢的 `prepare_page.gd` 与 `exploration_hud_overlay.gd` 共用 `pocket` 的 6×1 装备栏与 `battery` 的 1×1 槽。点击已装备手电展开电池槽，物品只通过 `place()` 移动。手电本体的 `cell_charge` 存储电量，`installed_charge` 读取当前装备手电的电池。换电把原电量换回来源格。`drop_pose()` 将扳手吸附到横向三格槽，预览和实际占位一致。`Equipment.icon_rotated()` 单独控制图标朝向。

单节整备的 `backpack` 用独立单槽表现，实际容量来自背包物品。`Equipment.plan/apply` 负责换包，储物界面按容量调整可见网格。手电、扳手、电芯和两个通用格之间的空白由 `ui/equipment_layout.gd` 统一计算。防护服 C 槽独立于 `pocket` 与手电的 `battery`，探索时拖入电芯和收包按 C 经 `dialogue/director.gd` 的 `swap_cell()` 回满探索时间，旧电芯留在来源格。

多车厢车门进入旧版出站整备。出站整备的仓库/背包转移通过 `refresh_inventory()` 原位更新格子和装备状态，避免原生拖放回调中重建页面。`loadout_bar.gd` 复用为整备和探索的四位置装备栏；整备时背包/口袋/主动纵向排列在右方，仓库与中间背包页及装备格统一使用 `CELL_PIXELS=36`，超大仓库滚动显示。`exploration_setup.gd` 跟踪已装备背包ID，装备/换装后自动展开储物页，卸下后折叠；普通物品转移原位刷新，不重置手动收起状态。`equipment_slot.gd` 支持单件背包/主动装备拖放及点击展开背包，口袋使用通用CargoGrid。`equip_active(id,source)` 原子处理原装备回存与背包容量校验；`cargo_has_tool` 只读取传入物品集合，`carried_tools` 显式计入主动位，防止容量预测受旧装备干扰。

CargoGrid保留当前绘制命令使用的纹理资源引用，确保原位刷新期间即使物品目录重载，既有格子的纹理也不会因资源释放而变白。

装备物品事务由 `items/equipment_rules.gd` 负责：单件主动位2×2、背包装备位3×4、装备栏6×1。背包装备物品独立于内部 `inventory`，小/大背包容量5×4/6×5，未装备容量为0。容量变更、原装备回存和重新整理先计算完整方案，成功后统一提交。旧档按原容量迁移出实体背包，旧主动物品超过2×2时保留到其他储物空间，不删除物品。新版本以 `backpack_item` 和 `pocket` 保存；`wide` 只是兼容输出，不能决定容量。

`fits()` 和所有边界检查只验证实际占位格，允许空白画布越界；保存允许必要的负锚点。拖拽载荷记录未旋转的抓取格，落点按当前旋转/镜像转换，避免抓住物品中部时错位。原位UI与存档修复、装备更换、出发整理共用真实占位规则。

### 通用储物组件

`storage/storage_component.gd` 按物品的实际占位格检查能否放入，寻找空位并执行整理。容量配置独立于物品本身的占位。

物品通过 `tags: ["storage"]` 与 `storage: {"width": 5, "height": 4}` 定义储物能力。背包栏接受任意具有此能力、且自身占位能放入装备栏的物品；`equipment_rules.gd` 只处理装备交换、容量检查和原子提交，不再按物品名称写死容量。小/大背包是两份普通目录定义。装备储物格在整备与探索中支持滚动，保持格子尺寸；没有装备时没有额外容量。固定储物柜与预备仓库容量保存在 `storage_sizes` 中。
