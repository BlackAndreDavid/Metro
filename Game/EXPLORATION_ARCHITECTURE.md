# 探索模块详细架构

本文对应当前 `home.tscn → exploration_setup.tscn → exploration.tscn` 流程。探索由 Home 加载并复用其状态对象；线路图是同级独立场景。地图编辑与 NPC 剧情操作见 [编辑器 README](../tools/editors/README.md)，本文集中说明运行时数据流。

`shared_map.layout` 指向街道组合场景。出发时 `scene_layout.gd` 将独立街道和可复用素材节点转换成共享地图的街道、视觉、障碍及交互数据，再由原有内容登记器展开物资。原 JSON 街道按 `legacy_row` 对应。额外街道按稳定 ID 配对，地下街道进入后暂停辐射，回到地面时恢复时限。节点上的绘制和交互坐标都换算到街道局部系，切换时继续使用同一趟探索状态。

## 1. 分工与依赖

| 文件 | 当前职责 | 调整入口 |
| --- | --- | --- |
| `scripts/home.gd` | 页面切换、整备仓库、出发/撤离、输入桥接、背包和装备 UI、汽车面板、超时及设置暂停 | `confirm_departure`、`show_surface`、`update_surface_pack`、`check_trip_timeout` |
| `scripts/cabin_state.gd` | 背包/电池/租金/欠费/车电、探索时限、战利品与领取记录、拆车规则、存档 | `depart`、`roll_loot`、`pick_up_ground`、`salvage_vehicle_part`、`extract_at`、`fail_trip` |
| `scenes/game/exploration_setup.tscn` + `scripts/ui/exploration_setup.gd` | 整备页面壳和动态控件：防护服租赁、8×6预备仓库与背包拖拽、电池槽 | `panel_bounds`、`configure(home,message)` |
| `scenes/game/exploration.tscn` + `scripts/exploration.gd` | 页面布局和信号接线；把场景中的标签、街区、背包锚点交给 Home | 场景 Control 布局、`configure(home)` |
| `scripts/surface_block.gd` | 街区数据、人物位置、建筑/楼层/巷道切换、可交互目标、镜头、程序绘图与室内光照 | `BUILDINGS`、`LOOT`、`VEHICLES`、`JUNCTIONS`、`interaction`、`_draw` |
| `scripts/content/content_registry.gd` | 读取站点登记和地图 JSON | `entry/level/scene` |
| `scripts/content/npc_interaction.gd` | 探索 NPC 对话窗口，调用共用关系与事件模型 | `setup/show_node/advance` |
| `scripts/commerce/customer_dialogue.gd` | 条件、好感、阵营信任、跨日事件和效果去重 | `pending/enter/finish/apply_effects` |
| `scripts/surface_minimap.gd` | 从街区读取位置、已访问格及连接关系，绘制小地图 | `setup`、`update_location`、`_draw` |
| `scripts/cargo_grid.gd` | 共用网格控件：命中、物品图标、拖放/旋转预览 | `setup`、`_get_drag_data`、`_drop_data` |
| `scripts/auto_repair.gd` | 同济大学汽修等级、费用、各级可拆零件 | `COURSES`、`required_level` |
| `assets/shaders/surface_light.gdshader` | 室内暗幕与朝向手电光 | `lamp_position`、`facing`、`lamp_on` 参数 |
| `scripts/cabin_map.gd` | 地铁站辐射数据、站间路线，决定撤离接应车电 | `station_info`、`route` |

这里不是完整 MVC：规则已集中在 State，但 Home 仍同时承担页面、装备 UI 和探索协调。`exploration.gd` 是轻量接线层，`surface_block.gd` 则同时承担世界数据、交互和绘图。

## 2. 场景树与布局

```text
Home
├─ SettingsButton                         始终属于 Home
└─ Exploration (exploration.tscn)
   ├─ Background
   ├─ Timer / TimeBattery                   左上剩余时间与电池形进度条（z=20）
   ├─ StreetFrame (clip_contents=true)     全屏1280×720裁切视窗
   │  └─ SurfaceBlock                     地表世界 Control
   │     └─ InteriorLight                 setup 时创建的室内暗幕
   ├─ Minimap                             根据地图行列数自适应的小地图
   ├─ InteractionPrompt                   当前唯一 E 交互提示
   ├─ PackAnchor                          右侧404×536叠加区域，默认隐藏
   │  └─ 动态背包网格与一键操作
   ├─ BackpackButton                        右边框居中的背包开关
   ├─ LoadoutBar                            左上防护服、手电电池、扳手与可拖拽主动位
   ├─ StaminaLabel / Stamina                左下体力信息
   ├─ Status                              底部结果和错误提示
   ├─ VehicleParts                        检查汽车时由 Home 动态创建
   └─ NPC 对话窗口                         npc_interaction.gd 动态创建
```

页面按1280×720逻辑坐标布局。`exploration.tscn` 负责外部框架；背包的内部格子和装备按钮由 `Home.update_surface_pack()` 绘制，不能仅改 PackAnchor 就改变内部所有间距。默认移动背包格为48像素，电池槽52像素。

## 3. 整备到进入街区

```mermaid
sequenceDiagram
    participant Door as 车门
    participant Home
    participant State as cabin_state
    participant Page as Exploration
    participant Block as SurfaceBlock
    Door->>Home: use_hotspot("gear")
    Home->>Home: show_gear / exploration_setup.configure
    Home->>State: depart(loadout, radiation, loot_station)
    State-->>Home: 校验结果；成功则扣租金并开始90秒时限
    Home->>Page: 实例化 exploration.tscn（支持的站点）
    Page->>Block: setup(state,font)
    Page->>Home: 连接拾取、汽车、NPC、撤离和移动信号
    Home->>Home: 更新背包、装备、时间及照明
```

新整备字典为 `heavy/inventory_tools`，`carried_tools()` 从背包与主动位实体工具推导 `wide/light/crowbar/wrench`。8×6 `preparation` 是基地储物容器，不计入携带能力，探索中禁止访问；旧版直接调用的配置接口仍供兼容使用。State 校验高辐射时使用加强防护服、背包边界合法，以及没有正在进行的探索。v17存档保存仓库，旧版本迁移补齐四件初始工具。普通防护服租金30度、加强50度，走账户/欠费规则；与车厢电源余额分开。成功后设置装备、物资槽、出发站、真实时间截止点。

所有线路站点通过 `content/registry.json` 的 `shared_map` 进入同一张地表地图。整备确认后，Home 读取站点节点的辐射信息并加载 `scenes/game/exploration.tscn`；地表使用对应 `Station` 节点的街道和横坐标出生。撤离使用当前选择的站口节点结算，成功后车厢停靠该站。站点节点还携带线路图图标坐标及顾客引用。地图、日期和种子相同的探索共享物资位置与来源站标识。

在 Godot 中可直接打开 `scenes/ui/main_menu.tscn`、`scenes/ui/settings_panel.tscn`、`scenes/game/cabin_page.tscn`、`scenes/map/network_page.tscn` 和 `scenes/game/exploration.tscn` 查看页面。车厢按钮和站点详情等依赖存档的控件在运行时填充；地表几何可用独立内容编辑器或其 Godot 预览入口查看。

## 4. 世界数据与位置

`SurfaceBlock` 不是 TileMap 或 CharacterBody2D：它是一个 Control，地图、车辆和玩家主要通过 `_draw()` 绘制，没有为每栋楼、每件物资创建独立物理节点。

- 世界宽为 `segment × 最长街道的格数`，邮电模板默认3段×560＝1680像素。编辑器支持1～8条街道、每条1～8格，各街道可不等长。
- `row` 是从0开始的街道索引，邮电模板前三条为北/中/南；`player_x` 为当前街道水平位置。
- 小地图列由 `floor(player_x / segment)` 推导，显示当前地图拓扑并自适应间距；缺失的格子不绘制，巷口只连接相邻街道共同存在的范围；与地表像素、家具网格分别计量。
- `building` 空字符串表示街上，非空表示当前建筑ID；`floor_index` 表示楼层0/1。
- 邮电模板含9栋建筑、4辆车、10个物资点、3个撤离口；实际数量由当前地图定义。
- `apply_level()` 把 JSON 转为 `BUILDINGS/LOOT/VEHICLES/JUNCTIONS/STATIONS/NPCS` 等实例字段，`DEFAULT_*` 常量仅作回退值。
- `JUNCTIONS` 指定横坐标处的巷口，连接相邻街道；切街时保留巷口横坐标。
- `visited` 记录已访问的小地图格；`fares` 缓存各站接应车电报价。

A/D或左右键改变 `player_x`，走速188像素/秒，Shift 跑速282；街上边界为当前街道的两端，进入建筑后限制在建筑内部。检查汽车、NPC 对话、拖放背包或探索未开始时不处理行走。楼层切换和穿巷是位置状态变更，不是跳跃/物理攀爬。

## 5. 输入、交互与事件

Home 把 E 键转给 `SurfaceBlock.interact()`，B 切换背包，空格使用主动位，1键控制暗处手电。`interaction()` 每次只返回一个动作，优先级为：

1. 室外附近 NPC（对话/柜子界面中不返回新交互）；
2. 附近建筑柜子；
3. 室内楼梯、室内出口；
4. 地铁撤离口；
5. 街道巷口；
6. 建筑入口；
7. 附近汽车。

交互距离默认43像素。物资还要求街道、建筑ID、楼层匹配；拾取不依赖手电开关。`interact()` 对穿巷、进出建筑和楼梯直接更改世界位置，随后 `position_changed()` 刷新访问记录、照明和图形，并发出 `moved`。

| 世界信号 | 接收回调 | 规则/界面效果 |
| --- | --- | --- |
| `pickup_requested(slot)` | `pick_up_surface_item` | 再次校验超时、距离、背包容量，成功后领取槽位并刷新背包 |
| `extraction_requested(station)` | `extract_from_block` | State 检查路线和车电，扣接应耗电，改变车厢所在站，结束探索并回 Home |
| `vehicle_requested(id)` | `show_vehicle` | 暂停行走，创建零件面板；要求汽修等级和装备扳手 |
| `npc_requested(id)` | `Exploration.show_npc` | 创建 NPC 对话窗口，共用 customer_dialogue 模型；阻止行走，时限继续 |
| `moved` | `update_surface_position` | 更新地名、楼层、E提示，失去拾取距离时取消地面选择 |

背包拖放通过 CargoGrid 发出 Home 的选中/移动请求，再由 State 执行边界、重叠和朝向校验。R/滚轮旋转、右键/Esc取消；不是直接在绘图层里修改库存。刷新背包会重新生成侧栏，**保留 SurfaceBlock 实例**，因此人物位置、楼层和已访问格不会因整理背包重置。

## 6. 物资、汽车与电池

建筑的 loot_points 定义柜子相对位置、楼层、抽取次数、概率与候选权重。ContentRegistry.level() 将其展开为 LOOT，保留 legacy_slot 以兼容旧领取记录；loot_table.gd 使用站点/日期/柜子/轮次种子生成实际物品。State 的 `collected` 标记已领取槽位，背包放不下时不会先删地面物资。

自定义地图汽车 ID 自动加关卡前缀，避免不同关卡拆解记录冲突。汽车使用唯一ID，与 `AutoRepair.COURSES` 的等级及零件表连接。Home 显示可拆项，State 校验扳手是否装备、等级、是否已拆、背包空间，成功后加入库存。汽车检查面板可关闭，不重建街区。

手电使用独立安装的七号电池，基础耗电5%/秒；满电持续开启约20秒，不等于90秒探索时限。备用电池和安装槽之间通过共用物品规则移动。室内手电既改变可拾取判断，也驱动暗幕着色器；关灯后并非只把画面变暗，拾取规则也会改变。

## 7. 镜头、绘图与小地图

`camera_offset()` 让玩家水平居中并夹在世界边界。`_draw()` 依次绘制天空与远景、上一条街道的缩放视差、当前街道地面、巷口、建筑/室内、车站、车辆、物资、NPC 贴图及玩家。玩家使用临时防护服左右行走帧条，hero_view 位于暗幕及互动精灵之后，保证室内人物可见；最上层弹窗仍按场景树顺序遮挡世界。

进入建筑时 `draw_interior()` 绘制楼板、家具及楼梯；`InteriorLight` 暗幕按建筑范围布置，光源位置由玩家位置、楼层和朝向换算。

小地图通过 `map_connections()` 获取横向道路与巷道连接，监听 `moved`；当前格、已访问格和未访问格使用不同颜色，当前地图的撤离站单独标注。它只读街区，不独立拥有探索状态，也不决定实际道路可达性。

## 8. 撤离、超时与保存

探索截止点以 `Time.get_ticks_msec()` 计时，基础90秒。Home 每帧更新倒计时和手电；超时会走 `fail_trip()`，丢失背包物品及安装电池，并收取普通防护服300度/加强500度赔偿，不足走欠费规则，随后回车厢。

从当前站撤离不产生跨站接应路费；其他站按地铁路线站数×当前每站车电（随车厢扩建增加）计费。车电不足时保留探索状态并提示错误，不提前结束。

设置暂停 SceneTree；关闭设置时把真实经过时间补回截止点，防止菜单里时间仍被扣完。检查汽车或 NPC 对话不会暂停整个探索时限，只阻止人物移动。当前探索不是中途自动保存点；正常保存仍走车厢床铺结算/现有存档流程。

## 9. 常见修改位置

| 目标 | 修改位置 |
| --- | --- |
| 地表视窗、侧栏、小地图和文字的位置 | `scenes/game/exploration.tscn` |
| 整备界面尺寸和选项布局 | `scripts/ui/exploration_setup.gd` |
| 行走速度、交互距离 | `surface_block.gd` 的 `SPEED/REACH` |
| 街道宽度、行列及 NPC 位置 | `content/levels/*.json` 的 segment/cell_names/npcs |
| 建筑、巷口和车站位置 | 关卡 JSON；入口/楼梯算法在 `door_x/stair_x` |
| 物资出现位置与室内拾取条件 | 关卡 loot 数据、`can_take()` |
| 掉落种类、稀有概率和领取记录 | `cabin_state.gd` 的 `roll_loot/pick_up_ground` |
| 背包大小、占格、旋转和重叠校验 | `cabin_state.gd`、`cargo_grid.gd` |
| 手电耗电、探索时限、租金与超时赔偿 | `cabin_state.gd` 的相关常量及 `depart/fail_trip` |
| 车辆职业技能及零件 | `auto_repair.gd`、`cabin_state.gd` |
| 未来独立角色贴图或建筑美术 | `surface_block.gd` 的 `draw_player/draw_facade/draw_interior` |

内容编辑器保存的是共享地图定义，校验每个线路站点都有唯一的出入口。选站用于挑选 Godot 预览入口。NPC 对话在客户/NPC 编辑器维护，地图可用 NPC 的 `station` 字段或站点入口的 `customers` 引用角色 ID。历史站点 JSON 和场景保留作素材迁移参考。

## 体力、敌人与高亮

`exploration/player_motion.gd` 封装走速、1.5倍跑步、体力消耗/恢复、耗尽锁定、噪声半径和临时减速；SurfaceBlock 查询 Shift 与方向输入，更新 HUD、声音和动画。体力与敌人状态属于本次探索，不作为独立存档点。

`exploration/enemy.gd` 封装素材/碰撞、巡逻/等待、追踪/等待、0.1秒感知积分、扑击及恢复状态。怪物定义在 content/enemies.json，布置在关卡 monsters；碰撞使用脚底锚点矩形，检测同街道玩家，视觉优先于听觉。命中经 update_enemies() 扣 trip_deadline_ms、应用减速并提示。

`exploration/container_panel.gd` 管理柜子窗口，领取仍走 cabin_state.pick_up_ground() 的原子容量/旋转检查。世界互动图形实例化现有 highlightable_item.tscn，使用同一描边着色器与功能说明；车辆和站口使用 outline_only 蒙版，保留原图形。HUD 不再重复同一条功能提示。

街道 street_starts 为独立起点数组。移动、镜头、巷口重叠区、敌人边界与小地图都使用同一世界坐标；小地图连接分别计算相邻街道的局部格号。

## 全屏探索、主动位与物资点

世界铺满1280×720逻辑画面；右侧背包默认隐藏，B或背包按钮切换叠加面板，不改变世界尺寸及镜头。体力条在左下角，移除原站点/出发电量标签。`exploration.gd.set_pack_open()` 同步人物移动锁定；探索倒计时和怪物继续运行。

右上主动位由 `exploration/active_slot.gd` 管理。背包内选中物品后点击“装入主动位”，或拖到主动位；可以换装、收回，也可把主动位物品拖回背包并旋转。State 的 `active_item` 独立拥有物品，不占用背包格；换装时先验证旧物品能否放回，失败保持原状。空格触发 `items.json.active_use`：医疗包恢复25生命，水/口粮满足当日饮食；无主动效果的材料不会消耗。存档升级到16版，兼容旧存档（主动位默认为空）；探索失败时主动位物品随背包一起丢失。

建筑 `loot_points` 和关卡顶层 `spawn_points` 共用 `choices/chance/rolls`：`container` 为 `cabinet` 或 `loose`。建筑附属点可设 `outside:true`，改在该建筑所在街道地面生成；独立室外点的 x 是街道绝对坐标，建筑附属点 x 是相对建筑坐标。内容注册器展开后沿用原有领取槽索引，新增点采用稳定生成ID进行加权抽取。散落物资使用物品贴图与共用描边模块，领取后隐藏。室外或建筑 `light_level≥0.6` 会自动关手电；默认室内光照0.15。暗处同样允许按E或点击打开柜子、拾取物资。

敌人由 `exploration/enemy_view.gd` 作为门交互控件之后的子节点绘制，避免被门遮挡；保持正常 z=0，使背包、对话和设置仍在其上。脚步音轨与生成说明见 [音频说明](assets/audio/footsteps/README.md)。

## HUD 与照明调整

倒计时原先比全屏 StreetFrame 更早绘制，被其背景覆盖；Timer 与电池形 TimeBattery 现设为 z=20，进度低于或等于50%黄色、15%红色。LoadoutBar 集中装备和主动位，复用 CargoGrid 与 ActiveSlot 拖放。世界的 InteriorLight 保持最后一个子节点，覆盖人物、怪物、可互动物品及描边；HUD 在世界之外。探索物品禁用鼠标自动高亮及浮动标签，接近时仅显示边框，交互提示仍由 InteractionPrompt 显示。
