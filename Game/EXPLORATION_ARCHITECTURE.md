# 探索模块详细架构

## 正式探索

车厢整备调用 `Home.confirm_departure()`。只有 [street_district.tres](scenes/exploration/authored/street_district.tres) 登记的站点可以出站。目前开放海伦路、邮电新村、四平路、同济大学、五角场和四川北路。线路数据提供辐射和跨站接应费用，站口的 `Arrival` 提供实际出站落点。同一连接的两端使用同一个 `Pair Id`，切街时落在对端的 `Arrival`，并保留本次探索的计时、拾取记录和敌人状态。

| 模块 | 职责 |
| --- | --- |
| [探索页面](scenes/game/exploration.tscn) | 使用通用 HUD，提供街区、玩家、倒计时、交互提示、体力和背包 |
| [authored_surface.gd](scripts/exploration/authored_surface.gd) | 读取场景对象、处理移动和判定、切街、敌人、光照及小地图 |
| [street_piece.gd](scripts/exploration/street_piece.gd) | 为站口、建筑、车辆、柜子、怪物、NPC、物资点等暴露可编辑的场景属性 |
| [cabin_state.gd](scripts/cabin_state.gd) | 持有装备、库存、领取记录、计时、撤离、超时赔偿及存档 |
| [exploration.gd](scripts/exploration.gd) | 把世界信号连接到拾取、柜子、车辆、NPC 对话和撤离确认 |

街道根节点下的 `Rear / Middle / Front` 是可编辑的视差层。角色沿当前街道、建筑内侧或地库的地面移动；`Body/Shape` 参与水平阻挡，`Interaction/Shape` 决定按 E 的范围。建筑入口和出口显示相应的 `Exterior / Interior` 节点。小地图读取街道登记的坐标、连接和本次访问记录。

A/D 或左右键行走，Shift 跑步，E 与范围内最近的对象交互。B 切换背包，空格使用主动位，1 切换手电。背包、柜子、车辆及对话界面打开时锁定人物移动；探索计时仍继续。地库停计时，回到地面恢复本次出站的完整时限。改动背包装备时保留同一个街区实例。撤离经站口确认，跨站时结算车电，车电不足则继续探索。超时执行损失和赔偿规则，正常存档走车厢床铺。

## 场景物件与内容目录

- **柜子和地面物资**由街道节点定义。柜子可以设置 `Loot Rolls`、`Spawn Chance`、`Loot Weights`，地面物资还可以使用 `Item Kind` 或可选的 `DropPath`（`Path2D`）。曲线按弧长抽样，显示和交互区使用同一个落点。抽取由世界种子、日期、物件稳定 ID、轮次决定。柜子与散落物都走共用背包容量校验，装不下的物资留在原处。迁入的邮电柜子、地面水和汽车沿用旧存档的领取编号。
- **怪物**的场景节点提供出生位置、初始朝向、贴图和 `Hitbox/Shape`。`enemies.json` 仍维护巡逻、听觉、视觉和扑击参数。运行时用 `enemy.gd` 执行 AI，只在玩家所在区域推进怪物行动，受该区边界和障碍限制。命中扣除探索时间并暂时减速。
- **NPC**的节点引用 `customers.json` 的角色 ID。靠近按 E 接入交易共用的对话、前置条件、好感、信任和剧情进度。汽车继续使用汽修等级、工具和零件库存判定。
- Godot 场景保存位置、外观和交互范围。独立编辑器维护物品、怪物和角色目录。街道及车辆使用美术分支已有贴图，柜子和变异老鼠沿用临时贴图，可在 `Art` 上直接替换。[编辑器使用说明](../tools/editors/README.md#原生街道编辑)

## 独立编辑器与游戏界面

关卡管理通过 `street_graph_editor.gd` 生成并登记基础街景。双向步行连接使用相同的 `pair_id`，两端复用 `link_front.tscn` 或 `link_back.tscn`，并以「前往目标站」命名。后切换点继承前切换点的交互区和到达点结构，并配置自己的贴图。自定义 E 键提示保存在 `link_prompt`。普通场景编辑和关卡管理共用保存锁，关卡管理会检查场景版本。

独立编辑器把场景名称和编辑操作交给 `street_editor_bridge.gd`。桥接用 Godot 的 `PackedScene` 读取节点和贴图，保存时打包并写回登记的 .tscn。正式游戏和隔离试玩都用这份场景。若另一实例已保存新版场景，独立编辑器会提示重读。

柜子、车辆和 NPC 窗口放在探索页的 `InteractionLayer/Panels`。柜子窗口在 HUD 上方，打开时阻挡背包等场景交互，Esc 关闭。拾取仍走探索状态的库存容量与领取校验。

探索高亮与 E 键共用当前交互目标。有贴图时，复用 `highlightable_item.gd` 的 `set_item()` 和 `set_highlighted()`，描边从目标贴图继承绘制层级。无贴图时，交互区轮廓从对应对象继承绘制层级。两种高亮都随对象参与前景遮挡，并在离开范围、领取物资或打开交互界面后更新。
