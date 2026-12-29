# 杨浦与邮电新村街景 · 换图和打光

在 Godot 里打开 [四平路](scenes/exploration/authored/street_siping_road.tscn) 或 [江浦路](scenes/exploration/authored/street_jiangpu_road.tscn)。根节点下选 **街景光照**，关闭 **Lighting Enabled** 就能在 2D 视图里看底色。按左右方向键或 A、D 行走，靠近地铁口、商铺门、主楼门或车库按 E。

## 先替换一件素材

江浦路外景选 `Middle/院外楼群`、`Middle/院名墙` 或 `Middle/断栏与道闸`，在 **Texture** 栏换图。入口是独立的 `Middle/进入新华医院`。院内打开[庭院](scenes/exploration/authored/street_xh_yard.tscn)，可分别移动科研楼、儿科综合楼、小儿外科楼、连廊、门和车。儿科楼上的楼号、楼名是两个独立 Label。街边与庭院复用楼体，修改单侧外观时请另存贴图。

- 只改这一站时，给新文件起独立名字，再拖给这个实例。共用一份贴图的实例会一起响应同名文件覆盖。
- 替换用图按表中的像素画布输出，保留透明边。以下 Sprite2D 的原点均在画布左上角。若改尺寸，检查位置、门和灯，必要时同步调整投影范围。
- 只在图里画墙面、窗框、玻璃、衣物和剥落等固有色。门廊阴影、阳光、灯晕与人物投影交给运行时。室内预览请打开建筑或商铺根节点的 **Preview Interior**，两者分别查看。
- 全部新图放在 [yangpu 纹理目录](assets/textures/authored/yangpu/)。可直接编辑 SVG，也可给 Sprite2D 换成带透明通道的 PNG。文字用 Label，适合替换站名、科室和店招。

| 选中节点 | 画布 | 主要文件 |
| --- | --- | --- |
| `Middle/地铁站/Art` | 529 × 310 | `exit_slat.svg`、`exit_brick.svg`、`exit_glass.svg`。返程弹窗另读地铁站的 Station Picture |
| `Middle/树1` 至 `树5` | 600 × 684 | `plane_1.svg`、`plane_2.svg`。透明轮廓用于树影 |
| `Middle/建筑1/Exterior/外立面` | 1095 × 847 | 适用于带室内剖面的旧主楼，江浦路除外 |
| `Middle/建筑1/Exterior/门` | 289 × 213 | `doors_0.svg` 至 `doors_3.svg`，负责交互描边 |
| `Middle/建筑1/Interior/内侧` | 1095 × 847 | 一层可行走，上层为剖面背景 |
| `Middle/沿街商铺/Exterior` 下的外立面和门 | 490 × 266，125 × 146 | `shop_0.svg` 至 `shop_3.svg` 和 `shop_door.svg` |
| `Middle/沿街商铺/Interior/内侧` | 490 × 266 | `shop_room.svg`。共用[小店场景](scenes/exploration/authored/pieces/yangpu_shop.tscn) |
| `Middle/地库入口/Art` | 736 × 286 | `parking_ramp.svg` |
| `Middle/地库/Middle/地库背景` | 2668 × 611 | `basement.svg`，车辆和出口标记另放 |
| `Rear`、`Front` | 按各 SVG 原尺寸 | 云、天际线、地标、隔离栏和草叶。视差由街道根节点控制 |

## 九站和主要画面

| 街道场景 | 街段识别点 | 主楼外立面 | 室内底图 |
| --- | --- | --- | --- |
| [邮电新村（已封闭）](scenes/exploration/authored/street_1.tscn) | 弧形站口、通讯塔、绿邮筒、报刊亭和成排信箱 | post_house.svg | post_hall.svg |
| [四平路](scenes/exploration/authored/street_siping_road.tscn) | 百叶口、烟囱、五金水电、铁窗笼 | lane_house.svg | living_room.svg |
| [同济大学](scenes/exploration/authored/street_tongji_university.tscn) | 红砖、图文店、教学楼梯窗 | classrooms.svg | computer_lab.svg |
| [国权路](scenes/exploration/authored/street_guoquan_road.tscn) | 单车、玻璃雨篷、维修车间 | workshop.svg | repair_bay.svg |
| [复旦大学](scenes/exploration/authored/street_fudan_university.tscn) | 双塔、旧书店、校园办公楼 | campus_office.svg | computer_lab.svg |
| [五角场](scenes/exploration/authored/street_wujiaochang.tscn) | 高架网壳、商场广告架 | mall.svg | market.svg |
| [江湾体育场](scenes/exploration/authored/street_jiangwan_stadium.tscn) | 三拱门、器材仓 | depot.svg | storeroom.svg |
| [抚顺路](scenes/exploration/authored/street_fushun_road.tscn) | 斜框穿孔板、封板、水桶 | workers_block.svg | living_room.svg |
| [江浦路](scenes/exploration/authored/street_jiangpu_road.tscn) | 院名墙、断栏、28 号楼 | xh_stone.svg、xh_pediatrics.svg | 经庭院前往独立楼层 |

## 调灯

| 检视器字段 | 实际效果 |
| --- | --- |
| **Lighting Enabled** | 总开关，控制街景着色与七盏局部灯。游戏已有的室内外压暗、交互描边和手电筒各自保留 |
| **Street Saturation** | 杨浦八站和邮电新村默认 0.30。调低后，街道、店铺、室内和地库按明暗依次偏向界面的深紫、蓝灰和灰白。0 完全采用冷灰色阶，1 恢复原光照配色。局部灯光在调色后叠加，人物与界面保留自己的颜色 |
| **Sun Slope** | 正数从左向右，负数反向。四平路可比较 0.72 与 -0.72 |
| **Sun Energy**、**Base Tint** | 太阳强度和阳光颜色。设为 0 仍保留环境光和局部灯 |
| **Shadow Tint**、**Shadow Strength** | 调整环境冷色与树影、檐影强度 |
| **Haze**、**Breeze** | 调整空气透视、斜光和树影摆动 |
| **Weather Override** | 跟随游戏时，编辑器预览晴天，运行读取车厢的阴、小雨、雾、晴。可手动锁定 |
| **Facade Style** | 选择檐口与窗台形状。主楼更换类型时一起调整 |
| **Local Lamps** | 开关七盏 PointLight2D。单灯可改 Position、Color、Energy 和 Texture Scale，或关闭节点可见性。室内灯、柜台灯随进出自动切换 |

[灯光脚本](scripts/exploration/street_lighting.gd)读取五棵树、街坊、主楼和角色当前帧的透明轮廓。[二维着色器](assets/shaders/yangpu_light.gdshader)按街道坐标计算投影。HUD、拾取光标和手电筒在另一个绘制层。图像轮廓随换图更新，窗洞、雨篷及室内切面按原画布标定。改变楼体布局时要检查着色器中的 `eave`、`cutaway` 和 `counter`。树和主楼保持无旋转、正比例缩放有利于投影对齐。

## 邮电新村换图

这份街景保留在磁盘，已退出正式地图。可在 Godot 单独打开 `street_1.tscn`。站口方向取自[上海地铁关于邮电新村站 1 号口的说明](https://sghexport.shobserver.com/html/baijiahao/2023/05/08/1023101.html)，地点在四平路近新港路。建筑造型、邮筒、报刊亭和通讯塔为游戏设计。

| 位置 | 贴图与操作 |
| --- | --- |
| `Middle/地铁站/Art` | `post_exit.svg`。站名、线路、出口号在子节点，返程图片在父节点的 Station Picture。保留原来的 Arrival 坐标 (37, 4)。 |
| `Rear/通讯塔`、`Middle/绿邮筒` | `post_tower.svg`、`post_box.svg` 分开替换。 |
| `Middle/沿街商铺` | 外墙用 `post_shop.svg`，室内用 `post_shop_room.svg`，招牌可单独修改。 |
| `Middle/建筑1` | `post_house.svg` 同时用于远处的 `Middle/街坊1`。门用 `post_door.svg`，楼道与信箱用 `post_hall.svg`。 |
| `Middle/前往四川北路` | `post_way.svg` 为牌面，`post_arrow.svg` 单独随地图方向转动。牌上的去向文字可在 Godot 调整。 |

## 内容边界

九站按游戏横向行走节奏重排，地理距离、室内关系和街面店铺为美术设计。站间乘车沿用线路图。每站设有主街、商铺和地库。江浦路的主楼改为独立院区，其余七站继续用主楼剖面。地库沿用庇护和手电筒机制。

正式地图为杨浦八站和四个无站街区，站间 9 对、院区 5 对双向连接。四平路西侧的「西侧路障」带碰撞和「此路不通」标牌。邮电新村、四川北路和街道 2、3 均保留在磁盘，未登记进正式地图。站口和街道可分开布置。打开[街区总图](../tools/editors/README.md#街区总图)调整格位和连线，图中每格对应一份街景场景。

四平路保留树下铜线与地库备用电芯。江浦路外围换药包保留，原药库的一件普通 meds 移至庭院东侧。转运箱保留独立画面，旁边的固定拾取点提供氯巴占片。

## 防护服备用电芯

四平路地库的保底电芯仍在原处。下表四个点各放一枚普通拾取物，物品为 `suit_cell`，掉落概率为 0.3，关闭「按辐射抽取特殊物资」。在内容编辑器中选中对应场景的「备用电芯」即可调整。坐标相对父节点。

| 站点 | 位置 | 节点 | 局部坐标 |
|---|---|---|---|
| 同济大学 | 地库饮用水右侧 | `Middle/地库/Middle/备用电芯` | (1900, 375) |
| 抚顺路 | 居民楼进门往右 | `Middle/建筑1/Interior/备用电芯` | (492, 0) |
| 五角场 | 进地库往右，第一辆车与饮用水之间 | `Middle/地库/Middle/备用电芯` | (1410, 375) |
| 复旦大学 | 办公楼进门往左 | `Middle/建筑1/Interior/备用电芯` | (-320, 0) |

## 新华医院接线

场景基准目录为 res://scenes/exploration/authored/。各地面场景地面 Y=874。B1 挂在一楼的 Middle/地库，局部地面 Y=375。它没有单独的地图格。各行的端点与落脚点均为各场景局部 X，箭头由小地图格决定。

| 地点 | 场景或节点 | 小地图格 | 后续预留节点 |
|---|---|---|---|
| A 江浦路 | street_jiangpu_road.tscn | (2,2) | Middle/进入新华医院 |
| B 庭院 | street_xh_yard.tscn | (3,1) | Middle/J01 (1270,874) |
| C 一楼 | street_xh_lobby.tscn | (4,1) | Middle/J02_Window (854,874)、Middle/J02_Plan (1519,874) |
| D 候诊区 | street_xh_waiting.tscn | (4,0) | Middle/J03 (1047,874) |
| E 连廊 | street_xh_bridge.tscn | (5,0) | Middle/J04 (986,874) |
| F 地下医院 | C 的 Middle/地库 | 随 C | 下表使用 B1 局部坐标 |

| 连接 | 起端 X / 落脚 X | 对端 X / 落脚 X |
|---|---|---|
| xh_gate | A 1000 / 880 | B 1150 / 1270 |
| xh_peds | B 2040 / 1920 | C 270 / 390 |
| xh_west | C 1950 / 1830 | D 260 / 380 |
| xh_corridor | D 1750 / 1630 | E 260 / 380 |
| xh_east | E 1630 / 1510 | C 2600 / 2720 |

C 东厅 Middle/地库入口 X=3510 进入 F 的 Spawn (360,375)。F 的 Middle/回东厅 X=140 返回 C 的 X=3350。Middle/疏散梯 X=2680 通过 exit_landing 指向 ../../../WestLanding，仅回 C 西厅的 Middle/WestLanding (610,874)。塌方占 X=2180～2420。

下列路径相对 C 的根节点。标记均为 Marker2D，当前不占用交互。

| 预留点 | 节点路径 | 地库局部坐标 |
|---|---|---|
| J05 入口 | Middle/地库/Middle/J05_Entry | (360,375) |
| J05 通知 | Middle/地库/Middle/J05_Notice | (657,375) |
| J05 通道 | Middle/地库/Middle/J05_Passage | (1100,375) |
| J06 转运箱贴图左上角 | Middle/地库/Middle/转运箱 | (2095,184) |
| J06 唯一药品点 | Middle/地库/Middle/xh_b1_med_01 | (2200,375) |

xh_b1_med_01 已接成唯一固定拾取点。后续 J06 应订阅本次入格成功事件，见[药品交接](HOSPITAL_RECOVERY.md)。庭院的普通 meds 不参与检查。保留原 H06、抚顺路面谈和 6 号口积水封闭。
