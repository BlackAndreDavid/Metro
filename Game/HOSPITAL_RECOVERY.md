# 新华医院取药与检查站交接

第二锅接在 `codex/content-increment` 的本地提交 `ba582d5` 之后。使用 Godot 4.7.2 打开 `Game/project.godot`，从 `scenes/ui/main_menu.tscn` 进入 Home。现有 H06 和 I01 台词不变。本版停在确认交药、写入完成日，尚未播放第三锅剧情或发放邮件收发模块。

## 复现三个阶段

1. **正常交付前**　走完联系人里的 H06 约见，在抚顺路完成 I01。确认背包或口袋里有药品回收凭证。穿高级防护服从江浦路出站，进医院庭院再进 28 号楼，从西侧楼梯上三楼，穿过候诊区和玻璃连廊，从东侧下到一楼，向右下 B1。带好装电池的手电，按 **1** 照明。在转运箱旁按 **E**，携药和证件撤离。看到核销提示后，携药回抚顺路，打开交易窗口，右上角应有「交给医生 · 氯巴占片」。
2. **提前暂存后**　未面谈时沿上面的路线拾药，成功撤离。记录显示的是实际返站地点。若已开通异站接应，可以直接从抚顺路撤离。未开通时走江浦路原站即可。面谈后带证去记录中的站，在交易窗口右上角点「凭证领取暂存药品」。药盒替换凭证原格。若暂存在抚顺路，同次停靠即可领证、领药、交药。
3. **交付完成后**　在抚顺路交易窗口点交给医生。点取消时仍持有药品。点确认后药品消失，待办 1.2 完成，交付日已记录。保存再读取时检查 `Recovery.reward_pending(state)` 为真，没有提前发电、发模块或触发结局。

背包、口袋都满时，面谈仍会结束。腾出一格，在抚顺路交易窗口点「领取药品回收凭证」。丢证后同样操作。储物柜、整备区有证时，取出原证即可。确认出发时和检查时都要随身持有同一张证，空手返程不扣证。普通药包、场景通路、楼层、车辆、地库计时、押金和商店配置沿用原规则。

## 配置和文件

路径相对 `Game/`，工具和测试另标。点位在 [street_xh_lobby.tscn](scenes/exploration/authored/street_xh_lobby.tscn) 的 `Middle/地库/Middle/xh_b1_med_01`，局部坐标 (2200, 375)。复用转运箱美术与标准拾取闪光。庭院的 `meds` 保留普通用途。

| 文件 | 本次职责 |
| --- | --- |
| [items.json](content/items.json)、[item_catalog.gd](scripts/items/item_catalog.gd)、[item_definition.gd](scripts/items/item_definition.gd) | 两件 1×1 物品，`clobazam_tablets.required_permit = "med_recovery_permit"`。反向索引从此关系产生。使用独立的 273 × 273 透明贴图[氯巴占片](assets/textures/items/氯巴占片.png)和[药品回收凭证](assets/textures/items/药品回收凭证.png)。未改工作簿。Excel 只覆盖现有展示字段。 |
| [equipment_rules.gd](scripts/items/equipment_rules.gd)、[loot_table.gd](scripts/exploration/loot_table.gd) | 阻止装备、随机掉落。车厢状态同步拦截普通交易和通用物资增发。 |
| [street_piece.gd](scripts/exploration/street_piece.gd)、[authored_surface.gd](scripts/exploration/authored_surface.gd)、[loot_refresh.gd](scripts/exploration/loot_refresh.gd) | 声明周期与条件，注册来源，按实例确认回收。B1 固定点使用 `stable_id = xh_b1_med_01`、`spawn_chance = 1`、`refresh_policy = 3`、`once_condition = 1`，剧情拾取和特殊抽取关闭。 |
| [street_editor_bridge.gd](scripts/exploration/street_editor_bridge.gd)、[street_editor.js](../tools/editors/street_editor.js)、[catalogs.js](../tools/editors/catalogs.js)、[server.py](../tools/editors/server.py) | 物品页设置许可关系。站点与关卡 → 地面物资或柜子 → 刷新周期。可复制点位，检查重复编号、权重池、缺少标记、概率和许可。见[编辑器操作](../tools/editors/README.md#物资刷新与凭证)。 |
| [cabin_state.gd](scripts/cabin_state.gd)、[medicine_recovery.gd](scripts/core/medicine_recovery.gd)、[save_repair.gd](scripts/core/save_repair.gd) | 签发、核销、暂存、取回、交付、回收例外、保留实例来源。存档为原第 24 版，修复工具重排后对完整库存和检查站记录一起复验。 |
| [home.gd](scripts/home.gd)、[trade.gd](scripts/commerce/trade.gd) | 普通、异站、备用返站和超时救援的提示。在站服务位于交易窗口的收购列表顶部，独立于买卖托盘。 |
| [director.gd](scripts/dialogue/director.gd)、[quests.json](content/quests.json)、[quest_system.gd](scripts/core/quest_system.gd) | 面谈发证、旧档补证、动态待办和通知。1.1 奖励为药品回收凭证，1.2 试玩奖励显示邮件收发模块，正式版文案保留在 `full_game_reward`。 |

### 周期与唯一性

- 未配置的旧场景沿用原随机参数和短期键。新周期使用 `point/<街区>/<点位>`，嵌套地库插入 `garage/<地库>`，柜子末尾追加槽编号。B1 的完整来源是 `point/street_xh_lobby/garage/xh_b1/xh_b1_med_01`。移动或改显示名不改变来源。
- 例如固定拾取物选「每日」并填 0.4，同日进入同一点只看同一个结果。柜子选「每次出发」，设置三次抽取和各物品权重，每个槽独立。一次性「拾取成功」在入格后关闭，「成功回收」看返站幸存物，「任务完成」需要 `completion_flag`，已持有的同来源实例会阻止重复生成。可选 `required_flag` 用原剧情标记，不填 `plot/` 前缀。
- `content_flags` 中 `pickup/departures` 仅在成功出发递增，`pickup/day/` 只在成功跨日清理，`pickup/once/` 保存普通完成来源。每趟仅清理新增来源对应的短期键。入格后沿用物品实例的 `loot_source`，装入手电的电池用 `cell_source`。同名旧库存不能替代未带回的物品。
- 管制物不另写普通永久完成位。`checkpoint/item/<物品ID>` 仅记录来源和站名。非空站名表示暂存，空站名须对应唯一放行实物。再次外出确实丢失时只清掉该条记录，重新允许取药与补证。交药后由 `hospital_med_done` 永久关闭药源。重复实物、孤立放行记录等矛盾会拒绝读入并输出原因，不删改原档。

## 第三锅调用约定

下面的 `s` 表示 Home 使用的车厢状态，`R` 表示 `s.Recovery`。剧情读取结果或调用对应操作，勿再手动增删药品、凭证和奖励。

| 节点 | 查询和唯一操作 | 失败或未完成时 |
| --- | --- | --- |
| I01 / I02 | `director.finish_node()` 遇到 `set: meeting` 调用 `R.finish_meeting(s)`，同时完成面谈和首次发证。扩写时只把这一标记移至 I02 末尾。用 `R.held_at(s)` 查提前暂存，`R.locate(s, R.permit())` 查证件位置。 | `R.issue_pending(s)` 为真时到抚顺路用 `R.reissue(s)`。满包提示待领取，有证显示原位置。旧档只有 meeting 时不会重播面谈。 |
| I03 / J06 | `s.trip_permits.has(R.permit())` 记录成功出发时随身携证。入格成功由 `s.surface_pickup(slot, kind)` 发出，核对 `s.collection_key(slot)` 与完整 B1 来源。`s.collected.has(来源键)` 表示本趟已取。 | 失败的 `place / pick_up_ground` 返回 false，不发成功事件。自己的地面掉落捡回不重复触发。 |
| K01～K03 | `s.extract_at(站名)` 返回空串表示成功。`s._finish_return()` 在实际返站时执行一次，救援在丢包后执行。查 `s.station`、`s.checkpoint_notice`、`R.held_at(s)`、`R.released(s)`。到暂存站用 `R.claim(s)`。 | 车电不足、未解锁、非法目标或取消均不检查。无证返站只暂存药。错站、无证、重复领药均不动实物。调用后以 released 和实体判断成功。 |
| L01 / L02 | `R.locate(s, R.DRUG)` 返回容器及实体。仅在 `R.can_deliver(s)` 为真且玩家确认时调 `R.deliver(s)`。读 `s.has_story(R.DONE)`、`s.content_flags.get(R.DAY)` 和 `R.reward_pending(s)`。 | 仓储中的药须取出。重复交付无效。L01 实际发放成功后才调用 `s.mark_story(R.REWARD)`，即 `hospital_med_rewarded`。本版不写该标记。 |

## 本地验收

2026-12-30，Godot 4.7.2，隔离用户目录与测试存档。从测试前置剧情状态进入正式 Home、江浦路和医院，走路、按 E、撤离、交易窗口完成交付。未从序章连续手玩到结局。图形版在 1280×720 使用鼠标事件点击领取、取消、确认。测试未替换玩家存档，编辑器输出仅写隔离副本。

| 项 | 结果 | 实测内容 |
| --- | --- | --- |
| 01 | 通过 | I01 发证、带证取药、原格放行、抚顺路确认，重复交付无效，保存完成日和待领奖励。 |
| 02 | 通过 | 提前取药，异站从江浦路回抚顺路，暂存随实际站，跨日不刷。正式走图也测了江浦路原站暂存。 |
| 03 | 通过 | 证留柜中不放行，空手回站保留证件，普通物资不受影响。 |
| 04 | 通过 | 错站、缺证、重复领取、取消交付不改物品。背包全满时凭证原格换药，口袋也可领。 |
| 05 | 通过 | 满包面谈、待领取按钮、腾格补领、车厢仓储查重、旧档补办。 |
| 06 | 通过 | 丢下、捡回、再丢下，不重复发事件，同日下趟可取。 |
| 07 | 通过 | 超时三种结果分别为药丢失可重试、药暂存、凭证核销。背包丢失、200 度押金不退。 |
| 08 | 通过 | 接应锁定、缺电、无效站、取消撤离、换图不结算。备用回站与 Home 救援也验证过。 |
| 09 | 通过 | 放行药转仓、整理、存读档、重排修复、再携出和真实遗失恢复。 |
| 10 | 通过 | 固定、0%、100% 和 40% 点位。1024 个世界种子命中 388 次。重进同趟结果相同。失败出发和失败过夜存档不推进周期。 |
| 11 | 通过 | 同种不同来源、柜子中间槽、手动拖放与快捷拾取、装入手电的电池按来源回收。 |
| 12 | 通过 | 三类一次性条件，取药前、暂存、已领、已放行和交付后存读档。探索中正常保存仍被禁止。 |
| 13 | 通过 | 旧档、独立槽、新游戏、带与不带 Excel、矛盾记录拒绝。Qt 编辑器复制和保存，Godot 重新打开打包副本。非法概率、重复号、无效凭证 ID 和缺少完成标记均能报错。 |
| 14 | 通过 | 既有带教、普通药包、七号电池、电芯、车辆、柜子、交易及原站和异站撤离相关回归。 |

### 测试证据和范围

[统一测试工具](../test/tools/run_tests.py) 已登记新用例。本轮单独执行下列用例与相关回归。示例在仓库根目录执行，`GODOT_EXE` 指向 Godot 4.7.2。测试使用独立文件名。手动复测也建议指定空的用户数据目录。

```powershell
& $env:GODOT_EXE --headless --path Game --script (Resolve-Path test/cases/test_xinhua.gd).Path -- --ordered
& $env:GODOT_EXE --headless --path Game --script (Resolve-Path test/cases/test_xinhua.gd).Path -- --early
& $env:GODOT_EXE --headless --path Game --script (Resolve-Path test/cases/test_hospital_medicine.gd).Path
& $env:GODOT_EXE --headless --path Game --script (Resolve-Path test/cases/test_loot_refresh.gd).Path
& $env:GODOT_EXE --headless --path Game --script (Resolve-Path test/cases/test_loot_editor.gd).Path
```

- 正式地图两条路线分别通过 178、179 项检查。图形模式提前取药路线通过 192 项检查。三组专项分别通过 174、4154、15 项，其中包含逐种子重复断言。药品测试有意构造一份缺实物的异常档，预期会出现拒绝读取的警告。
- 另外 19 组既有用例通过，含交易 1094 项、带教 61 项、剧情 89 项、新闻 201 项、存档管理 38 项，街区遍历 12 个区块、14 对连接、28 次切换。未跑全仓库统一套件。
- 单独尝试的旧用例 `test_native_neighborhood.gd:152` 在解析阶段失败。基线 `ba582d5` 的运行脚本已无其引用的 `interaction_border`。未改旧原型或删减断言。图形流程和一次连通性回归结束时仍有两个对象未释放的警告。Qt 离屏测试有图形上下文回退日志，控件操作和保存检查通过。
- 当前机器的截图和运行记录位于 `test/results/medicine-1230/`，该目录由 Git 忽略。未提交测试存档。
