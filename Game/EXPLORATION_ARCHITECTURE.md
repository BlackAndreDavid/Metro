# 原生街景探索

车厢确认出站时，Home 从正式街区目录取对应站口并实例化探索场景。注册顺序与 Godot 内容编辑器一致；同站多个入口时，最后登记的入口优先。未登记站口的站点不出站。

| 内容 | 实际资源 |
| --- | --- |
| 正式街区目录 | [street_district.tres](scenes/exploration/authored/street_district.tres) |
| 探索和 HUD | [exploration.tscn](scenes/exploration/authored/exploration.tscn)、[exploration_hud.tscn](scenes/exploration/authored/exploration_hud.tscn) |
| 街景、车站、建筑、地库、角色和掉落 | [authored](scenes/exploration/authored) |
| 探索移动、碰撞、交互和光照 | [authored_surface.gd](scripts/exploration/authored_surface.gd) |
| NPC 发言、立绘和剧情入口 | [dialogue.json](content/dialogue.json) |
| 视图和场景保存桥接 | [street_editor_bridge.gd](scripts/exploration/street_editor_bridge.gd) |
| 新增站点关卡及双向步行连接 | [street_graph_editor.gd](scripts/exploration/street_graph_editor.gd) |

独立编辑器的「站点与关卡」由 Godot 读写正式 TSCN。Godot 可直接摆贴图、调碰撞、交互和落点。独立编辑器的「建筑」打开同一页的建筑筛选。「地图编辑」管理正式线路图和行车连接，街区步行出口使用关卡场景中的连接 ID。

可交互目标的 `Interaction/Shape` 与玩家的 `InteractionBody/Shape` 相交时，使用原贴图图层绘制白色描边。建筑门框的基准宽度为 4 个贴图像素，两道正弦波叠加后的单侧振幅上限为 1 个贴图像素。在间隔 0.5 秒的采样点，两道波分别从奇数点和偶数点开始平滑调整，相位和 18–36 个贴图像素的波长由伪随机噪声选取。其他已有描边的目标使用单道波形，基准宽度和振幅上限分别为 3 和 0.20 个贴图像素。振幅的渲染像素上限与各自的贴图像素上限数值相同。描边从原图轮廓向外绘制，位于贴图后方。建筑可用 `Highlight Art` 指向独立门图。进入建筑时，当前街道的外景亮度降至原值的 75%，建筑外层同时以原不透明度的 80% 显示。室内分支使用自身光照，出门恢复外景颜色。地库进入后暂停辐射计时。

地面拾取物以闪光标记和交互提示显示。

小地图显示当前格、周边格和配对连线。进入地图格时，屏幕顶部显示该格名称 1.8 秒。出口箭头方向从目标格与当前格的坐标差计算，上为前、下为后、左为左、右为右。斜向连接取跨度较大的轴，跨度相同时取纵向。左右箭头沿用原有前箭头贴图。

拾取点和柜子由 `authored_surface.gd` 按房间、稳定编号和柜内槽注册。`loot_refresh.gd` 为新周期提供随机用途和来源键，原有规则沿用原键和原随机序列。拾取成功才写入短期记录。每日点只在成功过夜后重置，每次出发点只在成功出发后更新。一次性点可按入格、回收或剧情完成停刷。回收检查跟踪具体物品，详见[管制药品与物品刷新](HOSPITAL_RECOVERY.md)。

NPC 的 `Character Id` 引用剧情角色；E 可触发 `character/<角色ID>` 的全局剧情。角色对白与物资市场各自独立，站点市场只读取本站库存和报价。

[编辑器架构图](../docs/editor-architecture.svg) · [操作说明](../tools/editors/README.md)
