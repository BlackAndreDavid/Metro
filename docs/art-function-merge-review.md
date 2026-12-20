# Metro-art 合入 Metro-function 审阅记录

目标基线 `cdecde191fcd281951bd88a2441a1e8d09b2f1c5`，来源 `e7bddc3003fb1b9c80350affdb6a47f385225c82`。开始时工作区干净，合并停在提交之前。

## 冲突处理

- `Game/content/dialogue.json`。保留 function 的逐句角色绑定、幕及事件数据。art 联系人剧情数据未覆盖现有内容。
- `Game/scripts/construction/construction_mode.gd`。保留 function 删除决定，继续停用装修家具。
- `Game/scripts/content/npc_interaction.gd`。保留 function 删除决定，继续使用统一角色剧情。
- `Game/scripts/dialogue/director.gd`。保留 function 全局剧情控制。art 聊天记录和联系人剧情未接入此控制器。
- `Game/scripts/exploration/authored_surface.gd`。保留 function 格子导航、门框双波和室外加暗。
- `Game/scripts/home.gd`。保留 function 页面延迟加载、单次读档和现有角色入口，另接入 art 任务通知信号。
- `Game/scripts/map/psd_rail_map.gd`。保留 function 正式线路地图渲染接口。
- `Game/scripts/surface_block.gd`。保留 function 精简探索基类。
- `Game/scripts/ui/main_menu.gd`。保留 function 预载和选档入口，菜单背景与按钮 PNG 使用 art。
- `Game/scripts/ui/pasocol_desktop.gd`。保留 function 正式地图图层接口，合入 art 任务列表、通知和电脑界面增量。联系人聊天控制器未启用。
- `Game/scripts/ui/prepare_page.gd`。保留 function 的站点目录检查与整备行为。
- `Game/scripts/ui/save_select.gd`。保留 function 三栏位摘要、单次校验与取消等待。
- `Game/scripts/ui/scene_transition.gd`。保留 function 的后台车厢资源加载和转场接口。
- `HANDOFF.md`。保留 function 交接记录并补充本轮。
- `test/cases/test_home_flow.gd`。保留 function 对当前功能结构的回归。
- `test/cases/test_renovation_workflow.gd`。保留 function 删除决定。

## 自动合入与适配

- 音效、音频服务、按钮动效、主菜单图像及线路信息面板来自 art。
- 保留 function 的用户存档目录，撤回 art 的 MetroMergedDemo 专用目录配置，避免旧栏位突然不可见。
- 撤离确认及线路信息面板新增了容器层级，回归用例按实际节点路径调整。
- art 新联系人系统与 function 全局剧情结构冲突，其剧情控制部分按约定保留 function。新增联系人脚本和素材在工程内，当前未完整接通联系人聊天。

## 验证

- Godot 无头通过车厢 30、探索 75、正式地图 239、电脑 15、剧情 46、带教 34、存档 29 项。
- 任务通知回归 QUEST_END 0，含任务接收、完成、重读及重开状态。
- 交易 24 项断言通过，模拟点击仍有离树视口错误输出。
- 本轮未完成真实 GUI 全流程和音频听辨。测试日志在 test/results/art-function-merge-review。

未提交、未推送。
