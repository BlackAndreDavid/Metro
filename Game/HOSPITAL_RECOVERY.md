# 新华医院取药与检查站交接

上一版本地提交为 `9bcf330`，本次沿用分支 `codex/content-increment`。用 Godot 4.7.2 打开 [project.godot](project.godot)，从主菜单进入。旧档已交付时回抚顺路补领模块，无须再进医院。没接到药品委托时先完成 H06 约见。

## 第三锅的触发点和操作

| 段落 | 触发位置和条件 | 结果与重试 |
| --- | --- | --- |
| I01、I01-A/B、I02 | 走完 H06，在抚顺路关闭消息窗或到站。先处理救援和检查站 | 只有实际暂存走 B。两线在 I02 最后统一发证，满包或旧档缺证可在车厢或交易窗口补领 |
| I02-1、I03 | 面谈后小 A 消息可跳过。钼钼入住且还需找药时，首次到江浦路触发 I03 | 从江浦路整备出发，缺证先提醒，未带备用电芯且有库存再提醒一次。返回整备不付租金和押金 |
| J01、J02 | 庭院进门自动触发，西厅空药房窗口和导览图分别按 E | 入住前不出现钼钼。可跳过调查，不影响上下楼 |
| J03、J04 | 候诊区小巴士按 E，连廊缺窗附近自动触发 | 巴士仅可调查。连廊沿用玩家镜头 |
| J05 | 进入地下医院时随行播放。墙上通知和淹没通道分别按 E | 保留紧急撤离通知和绕行说明，原有楼梯与出口不变 |
| J06、J06-A/B | 地下转运箱按 E 调查并确认拾取。入格信号在原药品点触发 | 已面谈走 A，可追加忘带证件对白。提前拾取走 B。取消和满包不显示获得，重试直接回到选择。丢弃再捡不重播 |
| K01、K02、K03 | 原检查站结算排队，无证暂存、有证核销、在暂存站成功领药 | K01 按结算时是否已面谈分 A/B。暂存站为抚顺路时可直接面谈、领证、领药、交药。救援先于检查 |
| L01 | 带已放行的药盒回抚顺路，自动面谈。仓储中的药先取出 | 确认才扣药。取消后车厢下方和交易窗口可重进。医生验药后委托人发模块，可稍后在本站领取 |
| L02、L03 | 交付日之后，电脑联系人「心如止水」有未读。读完后在抚顺路关闭通讯或下次到站 | 新增并完成回访待办。未读可跨日，略过小 A 或推迟领奖都不影响回访。防空洞和水泵只留伏笔 |
| MailInstall、MailBound、M01 | 点击车厢下方按钮手动安装，可提前或稍后再装。回访和安装结束后均交还操作。两者都完成且钼钼已入住时，走近她重新按 E 进入 M01，站点不限 | 首次安装反馈绑定与同步。最后一句后安静 1.2 秒，播放一次现有消息音，显示新邮件提示，再淡出。继续游玩恢复操作。返回菜单走原未存档确认 |

**存档**　交付日优先用 `checkpoint/delivery_day`，旧档缺失时用 `story["day/L01"]`，两者都无则使用首次识别日。只在原本允许的保存时机写盘。车载邮件模块沿用车载升级标记，不占背包格，不可交易。`hospital_med_rewarded`、`mail_installed`、`done/M01` 依次记录领到、安装、看完。继续后要用床铺存档，未保存就退回菜单会回到上一次存档。没有邮件正文或正式版邮件功能。

**代码边界**　[剧情表](content/dialogue.json) 和 [任务表](content/quests.json) 记录台词、分支及回访。四个 `street_xh_*.tscn` 沿用预留位置。公共脚本中，[导演](scripts/dialogue/director.gd) 负责排队、消息进度和确认，[车厢](scripts/home.gd) 连接出发、拾取和关闭通讯，[探索](scripts/exploration/authored_surface.gd) 调整箱子提示，[交易](scripts/commerce/trade.gd) 共用同一交付与领药入口。[对话视图](scripts/ui/dialogue_view.gd) 展示结尾，[电脑](scripts/ui/pasocol_desktop.gd) 标未读，[回收规则](scripts/core/medicine_recovery.gd) 记录结算、模块及日期，[存档加载](scripts/cabin_state.gd) 补旧档日期。[编辑器校验](../tools/editors/server.py) 和[选项面板](../tools/editors/dialogue.js) 支持操作后直接回游戏的选择。原有库存、检查扣物、任务系统、经济与全局计时规则沿用。委托人、医生、检查员与孩子缺专用立绘，采用姓名和正文，不借用钼钼或其他 NPC 的图。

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
| I01 / I02 | `director.finish_node()` 遇到 `set: meeting` 调用 `R.finish_meeting(s)`，同时完成面谈和首次发证。标记只出现在 I02 末尾。用 `R.held_at(s)` 查提前暂存，`R.locate(s, R.permit())` 查证件位置。 | `R.issue_pending(s)` 为真时到抚顺路用 `R.reissue(s)`。满包提示待领取，有证显示原位置。旧档只有 meeting 时不会重播面谈。 |
| I03 / J06 | `s.trip_permits.has(R.permit())` 记录成功出发时随身携证。入格成功由 `s.surface_pickup(slot, kind)` 发出，核对 `s.collection_key(slot)` 与完整 B1 来源。`s.collected.has(来源键)` 表示本趟已取。 | 失败的 `place / pick_up_ground` 返回 false，不发成功事件。自己的地面掉落捡回不重复触发。 |
| K01～K03 | `s.extract_at(站名)` 返回空串表示成功。`s._finish_return()` 在实际返站时执行一次，救援在丢包后执行。查 `s.station`、`s.checkpoint_notice`、`R.held_at(s)`、`R.released(s)`。到暂存站用 `R.claim(s)`。 | 车电不足、未解锁、非法目标或取消均不检查。无证返站只暂存药。错站、无证、重复领药均不动实物。调用后以 released 和实体判断成功。 |
| L01 / L02 | `R.locate(s, R.DRUG)` 返回容器及实体。仅在 `R.can_deliver(s)` 为真且玩家确认时调 `R.deliver(s)`。读 `s.has_story(R.DONE)`、`s.content_flags.get(R.DAY)` 和 `R.reward_pending(s)`。 | 仓储中的药须取出。重复交付无效。领取由 `R.receive_module(s)` 执行，安装由 `R.install_module(s)` 执行。 |

## 第三锅复测

### 主动交谈修订

- `L03` 沿用抚顺路到站和关闭通讯的原条件。安装由车厢里的按钮打开 `MailInstall`，选择稍后安装不会消耗机会。根据 `mail_installed` 判断实际安装情况，兼容已有 `done/MailInstall` 的旧档。绑定演出结束后可自由操作。
- `M01` 仅在 `momo` 交谈事件下注册，优先级 90，复用 `talk()`。完成回访、安装并入住后显示叹号，近距离显示「E 交谈」和昵称。处于其他对话、遮挡界面或片尾时隐藏。已在她身边可直接重新按键。结尾播放一次，不改变原本 E01～E03 的轮次。
- 单条待办 `m_mail_finale` 依次指向抚顺路领奖、安装、交谈。已装但未入住时隐藏。任务通知清除已过期的前一步，避免同时提示回访与安装。原有存档格式、正文、检查站结算和医院场景不变。
- 复测使用 Godot 4.7.2 和隔离目录。覆盖提前安装、回访后推迟安装、延迟领奖、异站存读档、远处按键、按键重复、背包遮挡、原地交谈、同济地库晚招募、继续后闲聊和交易探索、两个片尾按钮。读入实际交付后存档副本，图形模式从休息、次日消息到片尾和闲聊 92 项检查通过，消息音触发一次。编辑器副本保存、重开和分支校验通过。画面及日志在本机 `test/results/momo-1230/`，两张关键图在 `actual/L03-free.png` 和 `actual/M01-near.png`。未验收外放音量、其他分辨率和导出包。

### 修订前历史记录

2026-12-30 在 Godot 4.7.2 通过 [test_xinhua.gd](../test/cases/test_xinhua.gd) 执行。测试启动条件为已有车厢前置进度，使用脚本输入、真实场景、检查站和临时存档。没有直接写入本章的完成标记来代替主线流程。命令见[测试说明](../test/README.md)。本机日志与画面在 `test/results/finale-1230/`，不纳入版本库。

| 路线 | 结果 | 覆盖内容 |
| --- | --- | --- |
| 逐句常规 | 有窗口 273 项，无窗口 241 项通过 | H06 → I01-A → I02 → I03 → J06-A → K02 → L01 → 正常次日 L02 → L03 → 安装 → M01。取消交付后重新打开，结尾后读档、开车、买货、出门和回车厢 |
| 正常步速 | 188 项通过 | 从江浦路走到医院再回站。直达路线不拆车，入地库停表。实测返站余 40.085 秒。按行推进，未测玩家自行阅读总用时 |
| 立绘快进 | 230 项通过 | 所有物品确认仍需操作。提前安装、次日回访、结尾、确认未存档提示并返回主菜单 |
| 提前拾药 | 同站有窗口 279 项，无窗口 247 项，异站无窗口 244 项通过 | J06-B → K01-A → I01-B → I02 → K03 → L01。错站不取药。在抚顺路撤离时检查先于已约好的面谈。满包失败腾格重试 |
| 漏带证件 | 有窗口 298 项，无窗口 260 项通过 | 返回整备不扣款，先后提醒，继续时只出发一次。J06 忘带提示 → K01-B → 取证 → K03。未读跨两天，通讯中断续读。模拟第二锅已交付存档，补发一次 |
| 仅到医院、尚未入住、延迟领奖 | 分别 188、232、243 项通过 | 只调查未拾取走 A。未入住不播钼钼台词，不提前结束。回访后仍能补领及安装 |
| 检查站及旧档 | 200 项通过 | 药品或凭证丢失与重取、口袋幸存、救援优先、车电不足、丢弃再捡、原格领取、旧档日期回填与补证。故意冲突的库存样本按预期触发拒读警告 |
| 相关回归 | 全部通过 | 带教 61、对话 91、新闻 201、旧任务、探索 HUD 37、整备 73、装备储物 44、存档 38、刷新 4154、点位编辑 15。街区 12/12，14 对出入口双向行走 28 次 |
| 静态及编辑器 | 通过 | Word 与 23 段附录核对。305 句对白和旁白，另有 6 条操作与绑定反馈。检查剧情图连接，在副本验证 99 段、48 个事件，往返保存、修改台词、创建后续段、拒绝非法动作和无效跳转。Node 语法检查通过 |

有窗口的路线使用 Godot 渲染和测试输入，画布为 1280 × 720。消息音检查使用 AudioManager 实际播放事件计数，未验收外放听感。未做整章从新档开始的人工通读、所有分辨率和导出包验证。玩家三个存档仅加载到内存核对，未写回。旧档交付完成场景由测试中真实交药后保存并重新载入复现。

## 第二锅历史验收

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
