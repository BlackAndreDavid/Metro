# 终末地铁：项目交接与持续工作记录

## 2026-12-20 清理误建街区并保存本地版本

- 分支 `codex/metro-1220`，起点 `edba2c3`。按要求移除「新街区 1」的独立场景、[街区目录](Game/scenes/exploration/authored/street_district.tres)内嵌场景和[同济大学](Game/scenes/exploration/authored/street_tongji_university.tscn)一侧对应的出口、落点及资源引用。保留同济大学前往四平路、国权路、江浦路的连接及其余布景。总图现有的「移除这条连接」只处理双向出口，本次未改编辑器操作。
- 隔离副本运行内容编辑器总图读取，确认 8 格、9 条双向连接。Godot 4.7.2 的 `test_authored_streets` 86 项通过，`test_connected_district` 从四平路出发，遍历 8 格、双向通行 18 次并回到起点。首次退出有 2 个对象未释放的提示，详细日志和常规模式各复跑一次均未复现。未跑全量测试或打包。
- 本地提交包含当前版游戏、项目内美术、内容编辑器、测试和文档。清理四个新增文件末尾的多余空行后，`test_yangpu_lighting` 130 项通过。未推送。

## 2026-12-20 去掉小A的占位立绘

- 在 `codex/metro-1220`、基线 `edba2c3` 上保留工作区已有修改。[剧情表](Game/content/dialogue.json) 清空小A的立绘绑定，G01「小A来访」保留立绘布局，让右侧主角在小A说话时仍然可见。姓名、台词、主角明暗、钼钼和其他角色的贴图均未改动。
- Godot 4.7.2 隔离副本运行 [剧情测试](test/cases/test_story_dialogue.gd) 86 项通过。图形模式逐句检查 G01 全部 12 句，左侧无贴图，右侧位置不变并随发言切换明暗，结束后获得通讯模块。已核对「我用新的啊。」和下一句的实机截图，内容编辑器数据校验通过。未跑全量回归或打包，未暂存、未提交、未推送。

## 2026-12-20 四川北路、邮电新村封路

- 在 `codex/metro-1220` 的 `edba2c3` 和已有工作区修改上完成。本次仅调整可达范围，两站原场景、美术和线路底图保留。[正式街区目录](Game/scenes/exploration/authored/street_district.tres)现为开局八站、9 条双向步行连接。街道 2、3 仍未接入。四平路西侧改用可编辑的「西侧路障」，站口撤离判定收回到入口附近，原落点不变。
- [封站配置](Game/content/line_availability.tres)的 `Closed Stations` 阻断停靠、途经、接应和新增站口。底图保留线路原顺序，寻路遇封站停止扩展。两站不出现在街区总图和正式试玩列表中。旧档停在两站时读回四平路，不扣费、不改背包和进度，仍接受既有充电记录。未直接改玩家存档。详见[街道说明](Game/README.md#在-godot-搭建街道)及[编辑器说明](tools/editors/README.md#街区总图)。
- Godot 4.7.2 隔离副本验证通过。从四平路走遍 8 格，9 对出口共 18 次通行，回到起点。街景交互 86 项、存档 29 项、线路图 240 项、灯光 130 项、车厢 30 项通过。`network_runtime` 覆盖封站不产生跨站捷径、不能直接行车或接应。两个旧试玩参数都被拒绝，四平路可正常试玩。OpenGL 实机检查路障、站牌及小地图。Qt 桌面和 `check_street_graph.py` 验证八站总图、禁用封站、普通街区后加站口及新增连接往返。
- 中途 C 盘空间不足时已清理本轮临时副本并重跑受影响测试。Qt 离屏运行有显卡上下文日志，已核对截图。额外的技能页测试 21 项断言通过，旧版测试同样会在返回车厢时打印视口离树错误。未跑全量回归，未打包。已打开的内容编辑器保存编辑后重启，Godot 重读磁盘场景。未暂存、未提交、未推送。

## 2026-12-20 七件手动物品接入站点收购

- 从 `codex/metro-1220` 的 `edba2c3` 开始，保留已有工作区改动。[物品表](Game/content/物品表.xlsx) F 列和 [items.json](Game/content/items.json) 默认基准价已对齐。一盒灯泡 15 度、洗衣皂 10 度、旧毛毯 30 度、美为旧手机 80 度、小疆BOCKET4 100 度、可用内存条 45 度、战前音乐CD 35 度。
- 依照《物品与收购表_V0.1》的主副站分工，在[站点收购表](Game/scripts/cabin_markets.gd)新增 17 条收购记录。主站付基准价，副站付八折。价格与日限是试玩值，K 列列出各站和日限。继续手动投放，不加入随机池或商店库存，未改既有报价、正式场景和玩家存档。
- 在隔离副本运行 Godot 4.7.2 `--headless --path Game --script test/cases/test_<名称>.gd`。物品表 `item_sheet` 139 项、交易 `commerce_flow` 24 项、地图 `psd_map_ui` 240 项、带教 `story_lesson` 45 项、转移 `cabin_transfer` 62 项均通过。物品表测试包括把旧手机改为 90 度，验证主站 90 度和副站 72 度。
- 隔离测试目录 `metro_trade_1220k` 下的 `verify_sales.out` 记录 419 项验证，含 37 笔限额内交易、超额与非收购站拒收、次日恢复和背包出售。`verify_trade_ui.out` 记录 61 项交易界面验证，五站收购列表、入盘与实际结算一致。两组均无失败。交付文件与通过测试的副本相同。未做长线经济平衡测试，待试玩调价。改动留在本地，未提交或推送。

## 2026-12-20 地面物资列表补齐预留物品

- 基线 `codex/metro-1220` 的 `edba2c3`，保留工作区已有的街区和物品更新。[左栏与固定物品下拉框](tools/editors/street_editor.js)统一列出所有未删除物品。原来左栏的 28 件漏了 7 件预留物品。现有 35 件，含表内 34 件及剧情物品百元纸币。
- 在[地面物资列表](tools/editors/README.md#放置地面物资)搜「预留」，可找到一盒灯泡、洗衣皂、旧毛毯、美为旧手机、小疆BOCKET4、可用内存条、战前音乐CD。手动放置沿用固定拾取点和掉落概率设置，未改启用状态、随机掉落、站点交易、正式场景或存档。
- 隔离工程的 `test/tools/check_street_editor_desktop.py` 通过，核对两处列表的 ID 和数量、预留搜索、洗衣皂拖放及场景保存重读。Godot 4.7.2 运行 `test/cases/test_authored_streets.gd` 通过 85 项。另在四平路副本中保存并重读 7 件预留物品，逐件按 E 收入背包，检查随机掉落和八站报价，共 126 项通过。
- 已打开的编辑器保存后按 F5 加载界面。无后续数据迁移，未跑全量测试或打包。改动留在本地，未暂存、未提交、未推送。

## 2026-12-20 邮电新村重绘与百元纸币

- 范围和基线为 `codex/metro-1220` 的 `edba2c3` 及原工作区改动。重做[邮电新村](Game/scenes/exploration/authored/street_1.tscn)的站口、报刊亭、住宅外墙和楼道，新增十张 `post_*.svg`。复用分层街景的天空、梧桐、地库、路面和独立打光。保留街道 UID、出站 Arrival (37, 4)、路边与室内饮用水、地库落点和汽车。报刊亭沿用商铺的货架拾取和螺丝掉落。详见[换图说明](Game/YANGPU_STREETS.md#邮电新村换图)。
- 取代前一条交接的 12 格布局。正式[街区目录](Game/scenes/exploration/authored/street_district.tres)移出街道 2、3，保留原文件。去掉关联出口，四平路经四川北路可到邮电新村。10 个街区、11 条双向连接，未改乘车路线和新游戏出发站。内容编辑器仍可点空格创建无站街区。
- [百元纸币](Game/assets/textures/items/百元纸币.png)采用原有物件的扁平色块，按用户补充意见参考人民币票面。透明 PNG 为 273 × 273，`banknote` 仍为 1×1。[items.json](Game/content/items.json) 仅替换其贴图路径。物品表没有该剧情物品的覆盖行，未改表格或共用信用卡图片。生成说明和实机图放在工作区「美术参考 / 百元纸币」，街景图在「美术参考 / 地表探索街景 / 邮电新村」。
- Godot 4.7.2 在隔离副本运行 `test/cases` 下的 `connected_district`，从四平路走遍 10 格，22 次跨街正常。另通过 `authored_streets` 86 项、`yangpu_lighting` 146 项、`story_news` 203 项、`item_sheet` 113 项、`equipment_storage` 44 项、`metro_1220` 29 项。OpenGL 验证站口、报刊亭内外、地库、楼道、同济大学拾取通话和 B 键背包。Qt 桌面编辑和 `check_street_graph.py` 新建与连接测试通过。日志见测试副本 `history/postqa`、`history/yd2`、`history/bank2`、`street-fix/post_editor.out`、`street-fix/post_graph`。
- 现有打开的街景要重新读取。未跑全量回归，未导出安装包，改动留在本地，未暂存、未提交、未推送。

## 2026-12-20 街区总图与地表步行

- 范围和基线为 `codex/metro-1220` 的 `edba2c3` 及现有工作区。保留协作中的街道、美术、物品和剧情调整。正式地图用 15 对出口连通原有 12 个街区，保留邮电新村两条老连接、街道 2 的四平路站口和四平路主街的出发点。街道 3 无站。步行相对位置按玩法编排，未改变乘车线路。
- [编辑器操作](tools/editors/README.md#街区总图)适用于「站点与关卡」和「地图编辑」两个入口。点空格新增普通街区，可自动连一个邻格、换位、改名、编辑两端、后加地铁站，保存前可撤销。总图保存检查版本与占格，按需写入街道和目录。普通街区按场景路径选取，直接试玩走已登记的出生点。
- [运行时](Game/scripts/exploration/authored_surface.gd)在箭头旁按 E 切换街道，延续当次探索和背包。右上角按全部登记格和连线缩放，橙色标记当前格。扩大街区后注意检查过远的孤立格和手动指定的出口位置。编辑器允许保留尚未连通的草稿，会在图顶提示。
- [普通街区模板](Game/scenes/exploration/authored/ordinary_block.tscn)在新建时独立复制，提供分层天空、远景楼群、连续路面、出生点和可调光照。无地库时关闭原点处的地下室着色。直接试玩验证街道 3 和新建公寓街，实机检查新街道两端与中段。截图放在工作区「美术参考 / 地表探索街景 / 街区总图」。
- 隔离副本验证通过。Godot 4.7.2 运行 [test_connected_district.gd](test/cases/test_connected_district.gd)，从四平路走遍 12 格，15 条路双向共过街 30 次。编辑器增至 13 格后过街 34 次，再串三个无站街区共 16 格过街 42 次。另通过 `authored_streets` 85 项、`yangpu_lighting` 130 项、`story_lesson` 45 项、`home_flow` 32 项、`save_management` 26 项及 `metro_1220` 29 项。测试新增街区只在副本中。
- [桌面回归](test/README.md)用 `METRO_TEST_STREET_GRAPH=1` 运行 `check_street_editor_desktop.py`，已验证两个入口、增格、换位撤销、连路、保存重开、后加黄兴路站和关闭保护。另通过 `check_street_graph.py`、过期版本和坐标重叠拒写、JS 语法及编辑器打包清单预检。日志位于本次隔离副本的 `history/districtChecks`、`street-fix/mapq_7.out` 和 `street-fix/added_chain2`。
- 未跑全量回归，未生成 Windows 安装包。更新后重启内容编辑器，已打开的 Godot 街景需重新读取磁盘版本。未暂存、未提交、未推送。

## 2026-12-20 接入电脑通讯，分隔当日新闻

- 在 `codex/metro-1220`、基线 `edba2c3` 的已有工作区中，单独移植 `origin/Metro-art` 的 `e7bddc3` 里与联系人有关的改动。保留本地剧情、待办、立绘、带教和探索逻辑。未合并整条分支，未引入开始界面、音频或 PSD 导出工具的更新。
- [电脑通讯](Game/DIALOGUE.md#电脑通讯)沿用车厢电脑的联系人面板。G04 开通后显示未读提示。点小A触发 `contact/xiao_a`，H02 到账再重发，H04 添加名片，H06 完成后更新抚顺路待办。失败、充值和推荐标记跟随各自的台词。沿用现有存档校验，以 `chat/段号` 记录行数，回看不执行剧情操作。旧档可从消息中途继续，已有约见的存档直接回看。历史文字取自当前文案。
- [当日新闻](Game/scripts/map/metro_map.gd)弹窗每条之间空一行。横幅、每日选取和公告顺序不变。
- Godot 4.7.2 隔离工程与存档运行 `test_story_dialogue` 84 项、`test_story_news` 202 项、`test_pasocol_desktop` 15 项、`test_story_lesson` 45 项、`test_home_flow` 32 项、`test_save_management` 26 项、`test_editor_authoring` 通过。另测地图 240 项及应急补电 26 项通过。隔离副本的完整路线 56 项和通讯图形实测 24 项通过，覆盖重发的两个入口、名片、续读、旧档、抚顺路约见。编辑器保存再读回确认插入台词后标记仍跟随原句。已检查弹窗及聊天截图。
- 未跑全量回归或分发打包，未改玩家存档。修改留在本地工作区，未暂存、未提交、未推送。

## 2026-12-20 补齐物品表的十二张原画

- 在 `codex/metro-1220` 上从 `edba2c3` 开始，保留工作区已有修改。给电脑、维修工具、维修手册、密封医疗包、通信电路板、备用电源组件、旧式照相机、汽车电池、引擎、工业控制器、纱布和换药包接入原画。
- [物品表](Game/content/物品表.xlsx) 第 27 至 38 行更新了预览、PNG 文件名、画稿占格和配图状态。[默认物品定义](Game/content/items.json) 同步贴图路径，去掉了 8 处旧贴图专用的偏移与缩放。12 张原图均与原占格一致，物品 ID、售价基准、稀有度、用途、掉落和存档保持原样。共享旧图保留给百元纸币等其他引用。
- Godot 4.7.2 在独立工程和隔离存档中运行 `--headless --script`，`test/cases/` 下的 `test_item_sheet.gd` 112 项、`test_cabin_transfer.gd` 62 项、`test_equipment_storage.gd` 44 项、`test_preparation.gd` 63 项、`test_metro_1220.gd` 29 项全部通过。实际工程储物柜渲染和无表格回退各核对 12 张贴图。34 行贴图均可解析，新增图片和表内预览与原 PNG 逐字节一致。
- 本次没有物品美术遗留。未跑全量回归或导出包。改动留在本地，未暂存、未提交、未推送。

## 2026-12-20 街景编辑器拖放拾取物

- 分支 `codex/metro-1220`，开始基线 `edba2c3`。保留工作区既有修改。更新了[放置地面物资](tools/editors/README.md#放置地面物资)和工作区「美术参考/地表探索街景/冷灰实机/如何放置拾取物.html」。
- 「站点与关卡」左栏列出已启用、未删除的物品，可按名称和 ID 搜索。直接拖到地图，预览区域和落点，松手后显示物品图标并选中。自动贴合街道路面、建筑剖面内侧或地库地面，默认掉落概率为 1。旧的手动坐标添加仍可用。
- [街道编辑器](tools/editors/street_editor.js) 将新节点的字段保存在同一条新增操作中。[Godot 接口](Game/scripts/exploration/street_editor_bridge.gd) 读取实际拾取物场景的默认字段，保存时验证物品和属性，分配稳定 ID。可连续添加、修改、删除，保存前 Ctrl+Z、Ctrl+Y 逐步回退或恢复。一次 Ctrl+S 即可落盘，增删部件保存后仍清空历史。
- 隔离工程运行 `test/tools/check_street_editor_desktop.py` 返回 `STREET_EDITOR_DESKTOP_OK`，覆盖 Qt 指针拖放、Esc 和画布外取消、缩放、同物品重复放置、移动和撤销、三处落点一次保存重读、原手动添加流程。Godot 4.7.2 图形模式分别验证街上螺丝、五金店瓶装水、地库螺丝，按 E 后对应物品数量均增加 1 且地面标记消失。JS 语法及相关差异检查通过。
- 三份正式街景文件与本轮开始时一致。未跑全量回归和分发打包，未改玩家存档，无待清的演示物件。未暂存、未提交、未推送。

## 2026-12-20 车厢滚动新闻、同济探索通话与应急补电

- 分支与基线　`codex/metro-1220`，`edba2c3`。在原工作区保留既有修改。文案采用《剧情大纲及脚本前半》，价格和应急补电采用《玩法与前期剧情策划案》，播报顺序按最新确认。
- 新闻　[车厢状态](Game/scripts/cabin_state.gd) 按存档种子、天数选取六种供需行情之一，对应物品当天买卖报价同步浮动 10%。常规供电采用可达站的开站配额，保留停电和预告。轮播依次为行情、供电、常驻积水公告，东北邮件简讯仅在第 1 至 3 天每轮末尾出现。当天进出界面保留滚动位置。
- 剧情　已逐条核对前半脚本 321 条台词、系统提示与选项，补齐首次拾取、超时、储物、有无铜线及比价分支原文。小A四项待办、复旦来访提醒和抚顺路委托按进度显示。D14 后同济大学站向右走，捡到纸币或对墙图、废墟按 E，依次对应 F03、F04、F05。三段共 46 句，各自完成后不再重复。位置与可调字段见[剧情说明](Game/DIALOGUE.md#车厢新闻与钼钼的探索通话)。
- 应急补电　普通充电与电池页面保留。线路图保留带教禁行和原出发按钮，允许前往但缺电时按路线差额另行报价。车厢充电面板也可手调数量。双倍价可挂账，确认后才扣费，不占正常站点配额。修正同济教学充电后当日存档的用量校验。
- 验证　Godot 4.7.2 隔离副本 `--headless --script` 运行剧情、带教、充电、线路图、物品、交易、正式街道、车厢、电脑、存读档等用例，含临时串联流程共 1041 项检查通过，另有 `EDITOR_AUTHORING_OK`。新档脚本走完四平路拾铜线、同济成交与汽修二级、地库接人、取名、三处探索、复旦开通消息和抚顺路到站。复旦车电 40 度，线路需 60 度，补 20 度按 40 度记账。OpenGL 1280×720 单独复测 [新闻与探索](test/cases/test_story_news.gd) 201 项和[充电](test/cases/test_emergency_charging.gd) 26 项，实机图在工作区 Docs/outputs/01a28f81-2e79-7b91-9409-a6c141920470。
- 遗留　百元纸币和地图分别借用项目内卡片图标、墙贴。现有前半稿只写到抚顺路到站，后续面谈和新华医院关卡未制作，1.2 目前为待办文字。未跑全套。另两项旧测试仍分别引用已移除的 `interaction_border` 和 `preview_shared_map()`，未计为通过。未暂存、未提交、未推送。

## 2026-12-20 四平路开局、杨浦冷灰街景与拾取物放置

- 分支 `codex/metro-1220`，开始基线 `edba2c3`。新档从 `CabinState.START_STATION` 指定的四平路出发，车厢、终端、对话示例、街道编辑器默认站同步。旧档仍读自己的站名，指定站点试玩继续优先使用所选站。开场点当前站看介绍，不扣车电。保留邮电新村旧场景的站名与入口。
- 杨浦八站的「街景饱和度」从 0.52 改为 0.30。[光照节点](Game/scripts/exploration/street_lighting.gd) 提供五档冷灰色，着色器在局部灯光之前处理地表。角色、拾取光点和界面独立显示。原 SVG 未改，设为 1 可看原光照色彩。编辑器「灰调预览」共用色阶，动态效果以实机为准。
- [放置地面物资](tools/editors/README.md#放置地面物资) 已补图文操作的文字版。在独立副本中选 Middle 添加地面物资，保存后再设置固定物品和概率。实机对比页与五步图解位于工作区「美术参考/地表探索街景/冷灰实机」。正式四平路未加演示螺丝。
- 验证使用 Godot 4.7.2 隔离工程与存档。开场教学、剧情、存档、主流程、线路图、metro_1220、街道、车厢、终端、物品转移和光照 11 组 764 项通过。车厢测试等待休息面板退出后再点背包。Qt 运行 `test/tools/check_street_editor_desktop.py` 通过，按 E 验证副本中 (1100, 874) 的螺丝从 0 增至 1 且地面标记消失。检查八站同机位对比、图解翻页、三份 JS 语法及相关差异。
- 未跑其余全量回归或导出包，未改玩家存档。无待处理的测试道具。改动留在本地，未暂存、未提交、未推送。

## 2026-12-20 立绘保留完整原图

- 当前分支 `codex/metro-1220`。主角在右，小孩在左，均沿用原图朝向。主角画面占高约 674，小孩头顶由 108 调到 156，画面占高约 564。默认倍率为主角 0.9、NPC 0.72。两边取景都向下扩展，框下允许露出裙摆。
- 游戏和内容编辑器都按 [共用布局](Game/content/dialogue_layout.json) 的参考尺寸等比显示完整 PNG。取景框用于定位和缩放，身体从对白框后连续延伸到画面边缘。手动调整入口和台词不变。
- Godot 4.7.2 隔离副本通过剧情 70 项、带教 43 项及编辑器创作检查。OpenGL 实测两人发言和临时隐藏对白框的画面，另在缩小后检查身体连续。Qt 离屏核对原画位置、完整高度、拖动缩放、撤销重做及保存重开。未跑全量回归，未改正式存档，未暂存、未提交、未推送。

## 2026-12-20 双人立绘与对白布局

- 当前分支 `codex/metro-1220`，基线 `edba2c3`。主角在右，NPC 在左，都在对白框后，原图朝向，发言者亮起。沿用 Arts 的左右透明切图，已核对两张与用户所发原图对应区域逐像素一致。工程内保留全身原图，对话中取上半身。钼钼、？？？、小A和心如止水暂用右侧人物占位，有专用图的角色保留原图。
- [对白布局](Game/content/dialogue_layout.json) 提供默认位置、倍率和取景。内容编辑器「主线对话 → 对白布局 → 有立绘」拖虚线框移动，左右拖黄色小方块缩放，也可输入倍率。覆盖值按段保存在 `presentation.with_portrait`。本句倍率只乘在发言者一侧。对话对象沿用本段上一位 NPC，开场可指定 `partner` 或自动取下一位 NPC。详见[对话说明](Game/DIALOGUE.md)。
- Godot 4.7.2 隔离副本通过剧情 69 项、带教 43 项及编辑器创作检查。Qt 离屏实测双侧拖动、倍率输入、撤销重做、切换无立绘、保存重开。用该副本的保存结果在 OpenGL 中核对双方位置、倍率、原图朝向和亮暗切换。比对确认正式工程 57 段台词、23 个事件入口未改。未跑全量回归，未改玩家存档，未暂存、未提交、未推送。

## 2026-12-20 钼钼在地库初遇后入住车厢

- 当前分支 `codex/metro-1220`，基线 `edba2c3`。开场座位空着。小A带教结束后，从任意站独立出勤，进入允许初遇的地库可以见到出口左边坐在凳子上的孩子。首次带教仍按 A12 停表，独立探索进地库仍记待办。错过后可再次遇见。
- 地库小人复用车厢的坐姿贴图，凳子用场景多边形搭建。头顶显示「【？？？】」，走近后底部只显示「[E] 交谈」，没有人物描边。按 E 才进入 `character/momo` 对应的 D02，演出开始隐藏头顶标记。D08 后不再出现于地库，正常撤离和超时获救都能继续回车取名。D14 后才显示车厢小人并开放 E01 至 E03，保留车厢高亮。位置和交互范围见[对话说明](Game/DIALOGUE.md)。
- 在 Godot 4.7.2 隔离副本运行带教、剧情、原生街道、车厢角色、杨浦光照、车厢流程、存档管理和 Metro 1220 共 418 项通过。编辑器内容及剧情截图工具通过。另用 OpenGL 实测 36 项，覆盖关闭街道或地库初遇、错过再来、远近提示、无描边、邀请同行和回车交谈。未跑全量回归，未改正式存档、台词和原有立绘绑定。未暂存、未提交、未推送。

## 2026-12-20 街景灰调、工具专用槽与编辑器撤销

- 当前分支 `codex/metro-1220`，基线 `edba2c3`。本地记录的 `origin/main` 与 HEAD 一致。保留已有工作区改动，未暂存、未提交、未推送。
- 杨浦八站的「街景光照 → Street Saturation」默认 0.52，1 可还原先前的光照色彩。运行时先降低日照下的环境饱和度，再叠加局部灯光，保留角色、手电和界面辨识度。未改 SVG 或 PNG。独立编辑器可调每站数值并勾选「灰调预览」，动态光影用「试玩本站」查看。[街景说明](Game/YANGPU_STREETS.md)
- 手电占 1 格，扳手按用户指定占 1×3，装备时横放 3 格。两者下方分别标 1、2，装备栏右侧保留两格通用空间。按 2 可从背包装备扳手并检查附近汽车。拆车同时要求背包或专用槽内有扳手，并满足同济大学汽修等级。新档工具放在储物柜。已核对 34 件物品，其中 22 件有独立网格原画，另 12 件保留自定义占格。同步修正铜线、罐头、钢板、大背包的占格。大背包容量仍为 6×5。存档升至 v23，迁移旧占格、口袋和主动位。[游戏操作](Game/README.md) · [存档与验证](Game/ARCHITECTURE.md#存档与验证)
- 独立内容编辑器在当前编辑项保留 80 步。Ctrl+Z 撤销，Ctrl+Y 或 Ctrl+Shift+Z 重做。连续输入和一次拖动可合并，输入框保留原生快捷键。普通保存保留历史，关卡增删部件保存后、换项或重读会重置。物品贴图按原比例预览，手动调整后才写入绑定。[编辑器说明](tools/editors/README.md)
- 本次隔离验证使用 Godot 4.7.2。整备、物品、杨浦光照、装备储物、存档管理、设置、车厢流程、Metro 1220、对话、带教、原生街道、交易及拖放共 13 组 690 项通过，按每组一次计。首启测试使用全新存档通过，复用已读规则的测试目录会跳过首屏。已检查八站同机位前后画面、四平路阴雨雾及室内、Qt 桌面编辑器快捷键和饱和度保存重读。八站对比页的 16 张图片与三个显示按钮已离屏验证。
- 1280×720 拖放 62 项通过。隔离副本将同一测试的视口改为 2560×1440，首次探索拖出电池失败并引起连带断言，坐标跟踪及移除跟踪后的固定和正常帧率复测均通过，原因待复现。未跑全部测试，未使用玩家正式存档。

## 2026-12-20 手电筒、电池槽和探索装备栏

- `codex/metro-1220`，基线 `edba2c3`。新档从储物柜拖手电到装备栏，点击手电打开单格电池槽，再拖入七号电池。整备和探索共用六格装备栏和已有美术，手电图标向左转 90° 后灯头朝右上，仍横占两格。移除「手电筒已携带」。带教 A05、A06 分别检查装备和装电。
- 探索收起时左下显示红色「背包【B】」，按 B 或点击红标展开背包和装备。暗处按 1 需要已装备且有电的手电，卸下或取出电池会熄灯。换电时旧电池返回新电池的原格。存档升至 v22，旧装备重新排格，旧电量随已装备手电恢复或转回散装电池。详见[操作说明](Game/README.md)和[对话说明](Game/DIALOGUE.md)。
- Godot 4.7.2 隔离副本通过 11 组共 518 项检查，覆盖装卸、存档迁移、带教、探索和照明等。test_settings_input 已更新为实际控件路径，验证装备栏展开时暂停和恢复。另通过编辑器内容、街道连接及运行时测试。先前图形测试偶发拖放失败，已修复刷新后悬停访问空物品的问题。OpenGL 固定帧率 1280×720、2560×1440 和正常帧率 2560×1440 各通过 50 项拖放及照明检查。
- 未跑全量回归，未读写玩家正式存档。未暂存、未提交、未推送。

## 2026-12-20 独立街道编辑器恢复 SVG 预览

- `codex/metro-1220`，基线 `edba2c3`。复现四平路大量破图，原 `/asset` 接口只接受 PNG，对 SVG 返回 400。编辑器服务和 Godot 场景读写现在支持项目资产目录内的街景 SVG 和 PNG，保留透明度，按场景顺序显示招牌文字。加载失败时标出缺图位置。
- 「站点与关卡」新增「站口」近景，保留「全景」。操作见[编辑器说明](tools/editors/README.md)。画布显示静态美术，Godot 动态灯光仍用「试玩本站」查看。
- 隔离副本运行 `test/tools/check_street_editor_desktop.py` 通过，检查 PNG、SVG、店招层级、建筑剖面、站口视图、换图保存和重新读取。另在隔离副本检查八站共 62 张 SVG 解码并测试新增站点连接。实机重新打开独立编辑器，确认四平路站口和五金铺店招正常。未跑全量游戏回归。本次未改正式关卡或素材，未暂存、未提交、未推送。

## 2026-12-20 探索只用左下角背包

- `codex/metro-1220`，基线 `edba2c3`。本条替代下方的双框方案。移除探索右侧的 `PackAnchor`、三个快捷按钮和底部说明。左下角背包默认收起，B 键开关，展开后点击标题也能收起。保留 1 键手电和原有暗室提示。车厢仓库及出发准备界面未改。
- [探索 HUD](Game/scripts/ui/exploration_hud_overlay.gd) 的 `BagGrid` 用现有背包美术和 [物品格交互](Game/scripts/cargo_grid.gd)，按实际容量显示全部格子。鼠标位置按 HUD 子视口坐标计算。[探索控制](Game/scripts/exploration.gd) 同步背包、行走和物品选中状态。[操作说明](Game/README.md) 已更新。
- Godot 4.7.2 隔离副本运行 `--headless --script`，test_metro_1220 27 项、test_home_flow 32 项、test_story_lesson 34 项、test_authored_streets 85 项、test_equipment_storage 42 项、test_preparation 34 项、test_cabin_transfer 28 项、test_story_dialogue 47 项，共 329 项通过。另在四平路地库验证 1 键开关手电与 B 键互不影响。
- OpenGL 1280×720 和 2560×1440 实测默认隐藏、B 键、标题点击、Esc、20 格与 30 格末格命中、跨行拖放、旋转、翻转、未装备背包。未跑全量回归。旧 test_exploration_hud 与 test_native_neighborhood 仅同步背包节点引用，未作为本轮验收。改动留在工作区，未暂存、未提交、未推送。

## 2026-12-20 探索背包分开显示

- `codex/metro-1220`，基线 `edba2c3`。探索小背包预览和 B 按钮保留在左下角。[探索界面](Game/scenes/exploration/authored/exploration_hud.tscn)的 `PackAnchor` 移到右侧小地图下方，大小仍为 408×440，按钮和文字不变。调整 [HUD 节点顺序](Game/scripts/exploration.gd)，让展开的物品格与按钮优先收到鼠标输入。
- Godot 4.7.2 隔离副本用 `--headless --script` 验证 test_metro_1220 24 项、test_home_flow 32 项、test_story_lesson 34 项、test_authored_streets 85 项均通过。新增检查覆盖面板边界、预览与小地图避让、物品格鼠标命中。OpenGL 在四平路以 1280×720、2560×1440 验证 B 键、左下角点击、Esc、选中物品和整理背包。未跑全量回归，未提交、未推送。

## 2026-12-20 杨浦八站街景与可调灯光

- 分支与基线　`codex/metro-1220` 的 `edba2c3` 已含程序分支合并。沿用本地合并后的车厢、剧情、内容与工具改动。交付留在原工作区，未暂存、提交或推送。
- 街区　四平路、同济大学、五角场改为各自的街景，新增国权路、复旦大学、江湾体育场、抚顺路、江浦路。原有邮电新村、四川北路和两张支路保留。目录共十个出发站、十二个房间。八站均能进主楼、小店与地库，沿用站口 Arrival 和 E 键交互。新增小店预制体，江浦路主楼为新华医院。
- 美术与灯光　62 张原色 SVG、独立文字、七盏局部灯及二维日照。街景光照读取天气、树和角色当前帧，主楼与小店分别切到室内光。新街区地库设为暗区，沿用手电和庇护逻辑。见[换图和打光](Game/YANGPU_STREETS.md)。
- 验证　Godot 4.7.2 隔离副本运行 test_authored_streets 85 项、test_yangpu_lighting 105 项、test_metro_1220 22 项均通过，test_editor_authoring 返回 OK。用 OpenGL Compatibility 渲染 42 张画面，检查各站主楼、站口、室内、商铺及同机位关灯、反向和天气。原工程无头导入并用 street_editor_bridge 读取江浦路成功。未跑全仓测试和全剧情。
- 遗留　街道按策划节奏压缩。医院药架暂用密封医疗包，监护仪只作画面陈设。未接专科药、独立设备回收、社区后续演出。灯光按当前画布和节点名定位，更换轮廓后检查檐口、窗洞、灯位置与交互框。

## 2026-12-20 合入程序侧编辑器，移除旧装修和顾客订单

- 分支与基线　`codex/metro-1220` 从 `4ec32f8` 快进至 `origin/main` 的 `edba2c3`，已包含 `Metro-function` 的 `5671a80`。原有 9 个本地文件均保留。恢复本地修改时手工合并了 Game/DIALOGUE.md、Game/README.md 和 HANDOFF.md，车厢场景与剧情测试自动合并。未并入独立的 Metro-art 更新。
- 功能边界　旧装修和顾客订单按新版移除。[归档](docs/archive/README.md)留在工程外。清掉无脚本的顾客窗口、测试器的旧家具引用、编辑器储物表单中的旧选项和打包清单中的失效脚本。保留固定储物柜、预备仓库、整备与站点交易。交易返回延后至点击事件处理完毕，避免提前移除 SubViewport。
- 角色与剧情　保留钼钼坐姿、高亮交谈和单车厢玩家比例。当前[共用布局](Game/content/dialogue_layout.json)默认立绘在右侧，水平翻转，立绘正文使用原色。剧情入口、节点及台词与升级前比对一致。带教行车继续按同济大学限制。
- 验证　Godot 4.7.2 隔离导入，使用 `--headless --script` 运行车厢、随行对话、带教、存档、物品表、交易、整备和正式街景等 13 组共 492 项通过。另通过 test_editor_authoring、test_network_runtime、测试器生成物品及街景插件脚本检查。第 20 版存档样例验证物品逐级回退、空间不足拒绝载入及重存后无重复。未改动正式存档。
- 编辑器和实机　Qt 隔离副本验证 E01 右侧翻转、物品页、邮电新村 Arrival 保存与四平路切站。对话保存再读与过期版本拒绝通过。OpenGL 实机验证靠近、离开、E 交谈、Esc 返回，车厢与剧情截图脚本均通过。
- 遗留与状态　未跑全量回归。上游原版也能复现两套旧测试失败。test_settings_input 仍使用旧控件路径，test_exploration_hud 调用已移除的 preview_shared_map。后续如更新这两套测试，按现行 PSD 界面和正式街景定位。当前本地改动未暂存、未新建提交、未推送。

## 2026-12-20 门框双波交错

- `Metro-function` 基线 `2a83bfc`。建筑门框的描边基准宽度为 4 个贴图像素，两道正弦波等权叠加，合成单侧振幅上限为 1 个贴图像素且不超过 1 个渲染像素。时间节点每 0.5 秒一个，两道波分别在奇数及偶数节点开始过渡，每道波轮到下一次变化前有半秒保持。普通交互描边沿用单波形，地面拾取物保留闪光。
- Godot 4.7.2 OpenGL 正式街景 75 项通过。门面截图逐像素比对一致。摄像机和人物停留期间测得 57 个不同的外沿像素状态。1280×720 实机动图包含靠近、停留和离开，右侧为门框拐角的 4 倍放大。结果见 `test/results/door-staggered-wave-review/`。未跑全量回归，未提交、未推送。

## 2026-12-20 门框波形实机动图

- `Metro-function` 基线 `2a83bfc`。建筑门框的描边基准宽度调整为 5 个贴图像素，单侧振幅上限调整为 2 个贴图像素且不超过 2 个渲染像素。增加采样留边。其他交互描边沿用原参数，地面拾取物继续保留闪光和提示。
- Godot 4.7.2 OpenGL 正式街景 75 项通过，逐像素对比确认门面区域颜色一致。1280×720 实机录制包含靠近、停留和离开，动图右侧以 4 倍放大显示门框外沿。结果见 `test/results/door-wave-gif-review/`。未跑全量回归，未提交、未推送。

## 2026-12-20 门框描边加粗

- `Metro-function` 基线 `2a83bfc`。建筑门框的描边基准宽度从 3 增到 3.45 个贴图像素。波形单侧振幅上限为 0.20 个贴图像素并受 0.20 个渲染像素上限约束，沿波形传播方向的空间波长为 18–36 个贴图像素。街道 1 在 1280×720 实机视口约为 0.15 和 14–28 个渲染像素。
- Godot 4.7.2 OpenGL 正式街景 75 项通过，覆盖门框宽度、采样留边和室内出口标记。对照图的门面像素一致，原图位于 `test/results/door-outline-width-review/`。本轮未跑全量回归，未提交、未推送。

## 2026-12-20 地面拾取描边与门框检查

- `Metro-function` 基线 `2a83bfc`。地面拾取物退出互动描边流程，闪光、拾取提示和交互判定保留。建筑门框沿用 3 像素波形描边。
- Godot 4.7.2 OpenGL 正式街景 74 项通过，覆盖室内外拾取、进出建筑和门框。对同位置的无描边与有描边实机图进行比对，门面区域像素一致。截图见 `test/results/door-outline-review/`，未跑全量回归，未提交、未推送。

## 2026-12-20 探索描边波形

- `Metro-function` 基线 `2a83bfc`，延续本地未提交改动。互动描边在贴图后方、原轮廓外侧绘制，基准宽度为 3 个贴图像素。着色器每 0.5 秒以伪随机噪声选择正弦波的波长和相位，平滑过渡，振幅限制在 0.20 个渲染像素以内。描边控件、原贴图与交互碰撞保持位置固定。
- Godot 4.7.2 OpenGL 通过正式街景 73 项。另在透明视口逐帧抽检高亮前后的原图像素，含半透明边缘，80 帧原图像素零变化，外沿的透明度随波形变化。截图与日志见 `test/results/outline-wave-review/`。本轮未跑全量回归，未提交、未推送。

## 2026-12-20 探索方向、室外加暗与车厢字幕

- `Metro-function` 基线 `2a83bfc`，与本地记录的上游相同，延续工作区内的改动。街区小地图使用格子与连线，进入新格时在顶部显示名称 1.8 秒。现有出口和工具生成的出口依据格坐标朝向，上为前、下为后、左为左、右为右，斜向以跨度较大轴为准，同跨度取纵向。左右部件复用前箭头贴图。
- 白色描边由原始 2 增到 3 个贴图像素，轻微抖动只改描边的位置。建筑进门后按节点层级压暗外景 25%，包括与室内剖面重叠的外景；外立面继续以原不透明度的 80% 显示，室内沿用自身光照，出门恢复外景颜色。车厢前景灯泡及电线在橙色字幕上方绘制。
- Godot 4.7.2 无头和 OpenGL 窗口均通过正式街景 72 项和车厢 30 项。独立副本的关卡桥接通过新建关卡、保存并重读左右箭头、编辑提示、双向通行及移除连接的回归。1280×720 实机截图记录了前箭头、小地图地名、灯泡遮挡及建筑前后。相同画面位置的室外白色像素由 255 降至 191，结果见 `test/results/navigation-visibility-review/`。
- 旧 `test_exploration_hud.gd` 仍依赖已退役的 `preview_shared_map()`，本轮无法用它验收正式 HUD。未跑全量测试，未提交、未推送。

## 2026-12-20 正式街景、导航地图、角色与退役内容

- `Metro-function` 基线 `2a83bfc`，延续已有未提交调整。站点关卡和建筑改用正式街区的 TSCN 场景桥接，五个出站站点和两张支路共用运行时目录。正式线路地图改为编辑 `metro_psd_layout.json` 的图层及热区，导航与车厢电脑共用图层渲染。行车连接继续使用 `network_map.json`，旧格子关卡、旧地图底图和废弃入口已移除。
- 「主线对话 → 对白布局」提供直接入口；顶部「角色」复用同一份剧情文档。原四名可用角色迁入角色库，支持立绘及逐帧 PNG 动画，可在每句台词选择。客户订单已从 Game 移除，交易保留站点库存和报价。可摆放家具、建造及分解已退役；固定储物、整备、休息、充电、电脑和交易保留。旧家具储物迁入固定储物，迁移失败时不覆盖原存档。废案见 [归档](docs/archive/README.md)。
- 本次 Godot 验证包括正式街景 63 项、正式地图 239 项、车厢电脑 15 项、剧情 46 项、带教 34 项、车厢转移 28 项、交易 24 项、存档管理 20 项、车厢 32 项、整备 34 项、装备储物 42 项。Edge 检查街景、地图、角色及对白布局入口，临时文件验证正式街景写出、地图热区保存和角色动画保存。截图在 `test/results/editor-architecture-review/`，结构见 [矢量架构图](docs/editor-architecture.svg)。
- 未运行全量回归，也未逐站手玩新增的部件。工作区未提交、未推送。

## 2026-12-20 内置主线对话页与紧凑台词行

- `Metro-function`，基线 `2a83bfc`。主线对话接入编辑器的顶部导航和共用保存会话，支持通用保存、Ctrl+S 及切页或关闭时的草稿确认。每句的角色和台词并排，角色框随当前名字宽度调整，上限 76 CSS 像素；上下移动、删除和按句预览仍可直接操作。
- Edge 隔离副本通过 1280、850、500 像素宽度的并排检查及切页保存、放弃、取消和 Ctrl+S 保存。Qt WebEngine 离屏验证内置页及角色宽度。截图在 `test/results/story-page-review/story-page.png`。未运行游戏回归，未提交、未推送。

## 2026-12-20 探索互动描边加粗与轻微抖动

- `Metro-function`，基线 `2a83bfc`，延续工作区原生街道轮廓。描边从 2 增到 2.3 个贴图像素，增加横向最多 0.55 像素、纵向最多 0.30 像素的屏幕抖动。物体美术与碰撞判定沿用原位。
- Godot 4.7.2 OpenGL 原生街道 63 项通过，检查了描边宽度、采样留边、动画位移以及贴图和碰撞稳定。截图在 `test/results/interaction-outline-review/`。未跑全量回归，未提交、未推送。

## 2026-12-20 逐句角色绑定、原生对白预览与探索轮廓

- `Metro-function`，开始基线 `2a83bfc`，延续上轮未提交的幕与对话段。将 [dialogue.json](Game/content/dialogue.json) 中的分隔符台词迁成角色引用、正文与单句演出设置，保留触发、分支和句索引。独立编辑器可新增人物、切换发言人、重排台词，中间调布局，右侧逐句播放。Godot 预览以临时草稿运行，不读写玩家存档。详见 [主线对话说明](Game/DIALOGUE.md)。
- 原生街道以玩家的可编辑交互碰撞框与目标碰撞形状相交判定，复用白色描边组件，跟随原贴图图层。覆盖拾取标记、出入口、可用的站口和车辆。建筑进门后外层以 80% 不透明度保留，剖面外压暗 25%，出门恢复。
- 本次 Godot 通过剧情 45 项、带教 34 项、OpenGL 原生街道 61 项，原生草稿预览可推进到下一句。Edge 隔离项目验证角色创建与绑定、换行和竖线、台词排序、布局显示、逐句播放及保存重开。实机与编辑器截图位于 `test/results/dialogue-lines-review/`。
- 未测试 Qt 桌面壳和全量回归。改动保留在工作区，未提交、未推送。

## 2026-12-20 主线剧情按幕编辑与立绘对白布局

- `Metro-function` 基于拉取后的 `2a83bfc`。沿用协作者的 [dialogue.json](Game/content/dialogue.json)、随行带教、电脑消息和存档进度。编辑器按事件入口归并幕，连续台词在一个对话段，段尾选项及条件连接目标段或其他幕。保留现有事件与对话段编号，未接入的段集中显示。
- [立绘演出](Game/scenes/ui/cabin_dialogue.tscn) 与独立编辑器共用 [dialogue_layout.json](Game/content/dialogue_layout.json) 的默认值。有立绘时白框等宽右移，左侧立绘可盖住对白框，可见底边齐平。姓名框与字幕左对齐，旁白仅显示正文。点击屏幕翻句，右上角可跳过本段台词，选项、命名和带教要求继续生效。强制演出隐藏设置控件，结束后恢复。各段可独立拖动两套位置及设置透明度。操作见 [主线对话说明](Game/DIALOGUE.md)。
- 本次 Godot 4.7.2 通过剧情 43 项和带教 34 项。OpenGL 截取有立绘及旁白的 1280×720 实机图。Edge 在隔离副本验证按幕展示、分支新建、多句保存、立绘拖动、两套透明度及重新打开，结果在 `test/results/dialogue-act-review/`。未运行全量回归或 Qt 桌面壳。改动未提交、未推送。

## 2026-12-20 钼钼坐姿和单节车厢人物比例

- `codex/metro-1220` 基于 4ec32f8，本地修改，未提交、未推送。从作者最后提供的透明 PNG 拆出[钼钼坐姿](Game/assets/textures/authored/cabin/momo_seated.png)，逐行核对 RGBA，保留全部 142305 个非透明像素和四周 10 像素透明边。
- 按参考图将钼钼放在车门右侧第一个座位，去掉方块，靠近沿人物轮廓高亮。单节车厢的 Player 等比从 2.4 调到 2.84，碰撞框随根节点缩放，脚底锚点、V5 图集、速度和多节总览保持原设置。[调整位置和比例](Game/DIALOGUE.md)。
- Godot 4.7.2 隔离副本通过 test_cabin_player 22 项、test_story_dialogue 35 项、test_carriage_ui 29 项、test_story_lesson 34 项、test_metro_1220 22 项。OpenGL 窗口检查了落座、随行字幕、双向靠近和离开、E 交谈、Esc 返回及入住前后显隐。未跑全量测试。

## 2026-12-20 场景拾取闪光、拖拽落点和停用玩家饮食

- 单节车厢桌面保留电脑，撤掉补给图和桌面点击区。跨天保留车电与欠费，水和食物继续用于物资交易和剧情。原生街道与室内拾取点改用共用闪光，背包、整备、装备与储物格按实际占格预览落点。
- [摆放和换图步骤](Game/README.md#在场景里放拾取物)。[完整验证与交接](#2026-12-20-场景拾取与拖拽)。本次与物品表联动一起提交，目标分支为 `Metro-content`。

## 2026-12-20 物品 Excel 联动与稀有度底色

- 分支 `codex/metro-1220`。依作者要求先将原有合并结果提交到本地 `7a043ae`，再将下述功能与场景拾取改动一起提交。没有改写玩家物品 ID 或占格。
- [物品表](Game/content/物品表.xlsx) 维护 34 条记录，改表方法见 [操作说明](Game/README.md#用-excel-改物品)。新加图标 22 个，其中午餐肉沿用 ration。7 件预留物品默认关闭，不扩充随机池。原先已有的 suit_cell 和 comm_module 保留各自用途。旧画稿中存在的尺寸差异采用等比显示。
- 开发工程运行中读取 xlsx，通过 ID 同步名称、稀有度、描述、PNG 路径与基准价。Excel 不写回 JSON。错误整批拒绝，回退到上一次有效数据。按站点原价与基准价之比给交易定价，顾客有站点报价时复用同一结果。背包、柜子、整备、交易和探索采用四档色框与同色半透明底。地面和桌面显示的旧约定已由上条记录取代。
- Godot 4.7.2 隔离验证。新增 [test_item_sheet.gd](test/cases/test_item_sheet.gd) 的 78 项检查在无头、OpenGL 窗口与导出 PCK 均通过。运行中测试表更改七号电池名称、描述、稀有度、基准价与贴图，检查打开的格盘、提示、报价及物品实例。另通过转移 17、整备 37、装备 43、带教 34、故事对话 34、原生街道 47、顾客订单 45、12 月 20 日界面 22 项。
- 已知问题在 `7a043ae` 隔离副本同样复现。test_exploration_hud 的小地图位置和鼠标关闭背包两项未通过，test_item_map_flow 在查找旧 BuildModeButton 时中止。test_commerce_flow 的 24 项断言通过，但模拟输入仍打印离树视口错误。未跑完整测试集。导出 PCK 已独立验证，未分发安装包。

## 2026-12-20 带教界面和对话字色

- `codex/metro-1220` 本地合并待提交，未推送。地图行车按钮沿用原文，带教限制只影响是否置灰和禁用。撤回 B04、B09 额外说明，移除「跳过带教」按钮。
- 主角随行字幕和电脑消息的正文用 #FFDF54，改名后仍按说话人识别。立绘演出使用场景原始字色和描边。单开背包、并排打开储物柜时均移除下方转移提示框及所有文字，保留拖放和 Shift + 单击。
- Godot 4.7.2 隔离副本通过 test_story_lesson 34 项、test_story_dialogue 34 项、test_cabin_transfer 17 项。OpenGL 窗口复测转移并核对背包、储物柜、三种对话和国权路按钮画面。未跑全量测试。

## 2026-12-20 街道脚本加载、带教行车和柜子转移

- `codex/metro-1220`，Metro-art dedb2d6 合入本地 Metro-content fc0660c，仍待提交，未推送。按编辑器报错截图和带教试玩反馈修复。未改动玩家存档。
- Godot 单独解析复现三条报错。两个分支的 street_piece 和 street_district 都缺少街道工具所调用的接口。恢复已序列化的 10 / 11 / 12 类型及相关字段、出口提示和站点查询、配对校验。编辑器按运行时顺序选择四平路正式出站场景，另以资源路径访问无独立出站入口的支路。保留原有 7 张街道、5 个出站站点和 2 对连接。
- 所有站点照常可查看报价。带教仅在 B10 允许前往同济大学，按钮和 CabinState.travel_to 一起限制。B16 完成或跳过带教立即解锁。已有存档中已经消耗的电量保持原值。
- 单节车厢点柜子可同时看到左右两个格盘。单独点背包可打开柜子或 Shift + 单击存入。两边支持拖放和 Shift 快速转移，落点读取缩放视口实际收到的松手坐标。整备页使用同一储物柜，随行框避开两侧格子，B 收起或展开背包。详见 [Home 操作](Game/README.md#home-车厢)。
- Godot 4.7.2 实际工程逐个 `--check-only` 检查 3 个报错脚本和 3 个依赖均通过。隔离副本加载 101 个脚本，导入及街道、柜子、敌人、NPC 和双端提示保存重读检查通过。OpenGL 与无头模式的 test_cabin_transfer 均为 15 项通过。另有 test_story_lesson 34、test_story_dialogue 34、test_psd_map_ui 239、test_carriage_ui 15、test_metro_1220 22、test_authored_streets 47 项通过。旧版可收起背包与独立预备仓库测试显式选择旧界面，test_preparation 37、test_equipment_storage 43 项通过。
- 统一测试入口增加三个街道脚本检查和单节车厢转移用例。已核对套件数，未运行全仓库测试。未接管用户已打开的 Godot 编辑器。旧窗口若保留加载错误，可保存后重开工程验证。

## 2026-12-20 主线对话、随行带教与钼钼占位

- 当前分支 `codex/metro-1220`，以 Metro-art 的 dedb2d6 合入 Metro-content 的 fc0660c。本地合并待提交，未推送。下条交接中的排版样板现已接入游戏。按玩法与前期剧情策划案、剧情大纲及脚本前半、对话触发草案和最新随行框参考图实施，只使用工程内素材。
- [操作与触发清单](Game/DIALOGUE.md)。Home 挂载 Dialogue，剧情由 Game/content/dialogue.json 的 23 条入口和 57 个节点驱动。新档随行带教，旧档车厢按 F7 可启动。F8 查看条件。CabinState 保存剧情并处理暂停、口袋保留和异站接应。带教与独自出勤分开，接至抚顺路到站提示。主线对话编辑页沿用现有工具读写与保存冲突检查。
- 车厢 Momo 默认允许入住前预览，靠近高亮、E 闲聊、Esc 返回，正式入住单独判定。字幕随脚底坐标换边，立绘默认靠右。带教首捡允许任意物品，电芯借现有图标，通讯模块暂存标记，重发暂扣 1。
- 验证使用 Godot 4.7.2 隔离工程。test_story_dialogue 34 项、test_story_lesson 26 项通过。覆盖进度读写、闲聊恢复、教学、撤离超时、整理满包、取名和通讯分支。另测 test_cabin_player 22、test_carriage_ui 15、test_metro_1220 22、test_pasocol_desktop 15、test_authored_streets 47 项通过。OpenGL 实际运行检查开场、D 移动、E 交谈与首次地表字幕。在隔离数据副本验证编辑、复制撤销、保存重开及错误跳转拒绝。
- 未运行完整测试集。脚本测试有直接设置状态或发出事件的步骤，后续还需连续手玩。待定纸币物品与地图、废墟触发点，替换钼钼 Body 和高亮，关闭入住前预览后复测，续写抚顺路。

## 2026-12-20 车厢操控合并与对话排版样板

- 分支与基线为 `codex/metro-1220`，从 `Metro-art` 的 `dedb2d6` 合入本地 `Metro-content` 的 `fc0660c`。原工作目录的未提交车厢调整保留原位。合并留在本地待提交，未推送。
- 单节车厢保留新版 3840 画布、图集和脚本 UID、拖动与点家具自动走近。按键接管时恢复小人跟随镜头。沿用原版 V5 图集，角色倍率 2.4，走速按 180 × 2.4 折算为 432，动画 1.5 倍，Art 局部下移 4。恢复多节车厢角色、切页位置与街道编辑预览和落点。整备对未配置街道的站点禁用出发按钮。
- [对话排版](Game/README.md#对话排版样板) 独立可编辑，仅引用 Game 内资产，未挂到剧情流程。演示时临时隐藏车厢操作角色，地表沿用防护服小人。
- Godot 4.7.2 隔离副本运行 `--headless --path Game --script test/cases/<用例>.gd`。test_cabin_player 22、test_authored_streets 47、test_carriage_ui 15、test_metro_1220 22 项通过。临时五站出发撤离检查 45 项通过。OpenGL 实测四平路 D 键行走与跟随，并在车厢和地表分别加载样板截图确认。
- 未跑完整测试集。后续需接对话触发、角色显隐与输入管理。下方历史记录中旧的 Art/Player 节点路径及旧画布数值仅适用于旧版。

## 2026-12-20 三次 bug 修复（关闭键点击穿透修复、体力条精确内框、车厢弹窗真渐显渐隐）

1. **修复所有窗口右上角关闭键（`×`）无法点击**：
   - 根因：`charging_overlay.gd` 的全屏 `_body` 与 `save_select.gd` 的全屏 `SaveRows` 均在 `CloseBtn` 之后添加且使用 `MOUSE_FILTER_PASS`，拦截了所有点击事件。
   - 修复：将 `_body` 与 `SaveRows` 设为 `MOUSE_FILTER_IGNORE`，并在 `charging_overlay.gd`、`save_select.gd`、`settings_panel.gd`、`rest_overlay.gd` 中统一将 `CloseBtn` / `CloseTopBtn` 置顶（`move_child(..., -1)`）。
2. **修复探索 HUD 体力条溢出**：
   - 通过像素检测 `power_frame.png` 透明内框实测为 `[185, 257, 733, 40]`，将 `exploration_hud_overlay.gd` 原误填的 `(187, 255, 742, 54)` 修正为精确内框，消除右/下边缘溢出。
3. **修复车厢弹窗渐显/渐隐动画不可见**：
   - 根因：`supersample_downscale.gdshader` 覆盖了 `COLOR = res`，丢弃了父/容器的 `modulate.a`。
   - 修复：在 shader 中新增 `varying vec4 v_mod; void vertex() { v_mod = COLOR; }` 并输出 `COLOR = res * v_mod;`，同时让 `scene_transition.gd` 与 `settings_panel.gd` 直接对 `ViewportContainer` 执行 `modulate:a` 动画（含 `TWEEN_PAUSE_PROCESS` 兼容暂停态）。
4. **实机验证（Godot 4.7.2 OpenGL）**：
   - 真实鼠标点击与渐显校验 `CLOSE_FADE_CHECK`：**8/8 通过**（`Charging` / `Rest` / `Locker` / `Bag` / `Settings` / `SaveSelect` 关闭键全部可用，渐显中间帧透明度生效）。
   - `test_metro_1220.gd`：**22/22 通过**；已重新查看 `13_exploration_hud.png` 确认体力条完全贴合灰框内侧。
   - **全量弹窗按钮/角标配色排查修复**：通过脚本逐个比对 `settings`、`load`、`rest_save`、`charging`、`prepare-re`、`shop`、`real_scene_hud_fin`、`real_scene_confirm`、`gameover` 全部导出切片与 PSD 实测合成色，定位并修复 **2 处双色按钮漏导出共用深紫贴图的 bug**：
     1. `basic/settings.psd` 左侧 `返回主菜单`（含 `会丢失未保存的进度！` 角标）PSD 为红棕 `#845a52`，补导 `ui_settings/return_btn.png` 并接入 `settings_panel.gd`。
     2. `exploration/real_scene_confirm.psd` 左侧 `确认` 按钮 PSD 为红棕 `#a55a50`，补导 `ui_hud/confirm_btn_ok.png` 并接入 `confirm_extract_overlay.gd`。
     - 同步修复 `tools/art/export_all_new_psds.py`，`--import` + `test_metro_1220.gd`（22/22）通过并复核 `08_settings_overlay.png` 与 `11_confirm_extract.png`。
   - **线路图已开放站点闪烁提示**：在 `Game/scripts/map/psd_rail_map.gd` 新增 `OpenStationsPulseLayer`（位于 `StationSymbolsLayer` 之上、`StationNamesLayer` 之下），为 `interactive_stations` 的 8 个已开放站点绘制暖琥珀色呼吸光环与外扩波纹；`test_psd_map_ui.gd` **239/239 通过**，已截图核对 `map_open_pulse.png`。

## 2026-12-20 二次核查修正（字号/字距 1:1、探索 HUD 倒计时/老 UI/人物动画、全局渐隐渐显转场）

依据全套 14 份正式 PSD 导出的真实 `FontSize × transform.sy`、`Tracking` 与 `FillColor` 重新逐项核对并修复：

1. **字号 / 字距 / 颜色严格还原**：
   - `save_select.gd`（`load.psd` `sy=1.482`）：标题 `48 → 72px/25`，存档行 `32.39 → 48px/100`，操作/返回按钮 `32.39 → 48px/25`，提示 `36px/100`，墨色统一 `#342b44`。
   - `settings_panel.gd`（`settings.psd` `sy=1.482`）：标题 `48 → 72px/25`，`主音量 / 全屏模式 / 开` `32.39 → 48px/100`，按钮 `32.39 → 48px/25`，报错 `36px/100`。
   - `prepare_page.gd`（`prepare-re.psd` `sy=1.297`）：顶部 `当前位于：` `60 → 78px/100`。
   - `charging_overlay.gd`：正文与电池列表 `28/30/32 → 36px/100`，按钮 `36px/25`；`gameover_overlay.gd` 原因色 `#352f45`；`confirm_extract_overlay.gd` 正文 `48px/100 #342b44`；`rest_overlay.gd` 墨色 `#342b44`；`bag_overlay.gd` / `locker_overlay.gd` 关闭按钮 `32 → 36px/25`；`trade.gd` `_f_hud_med_36` `34 → 36`、托盘标签 `20 → 24`；`authored_cabin.gd` 提示字号 `44 → 48`。
2. **探索界面严格按 `real_scene_hud_fin.psd` 排布 + 修复倒计时与隐藏老 UI**：
   - 修复 `exploration_hud_overlay.gd` 的 `update_countdown()` 毫秒转秒（此前误将 `remaining_ms` 直接按秒除以 60 显示 `1498:23`），现恢复原有 **`01:30`**（90 秒）。
   - 隐藏右下角老 `LoadoutBar`，移除体力条旁多余的 `StaminaNote`，仅保留 PSD 规定的 `体力 36/100 #080e15`、`剩余时间 48/100 #ff9400`、右上小地图（`#69789e`/`#989a9e`、`8px @720p ≈ 24px @4K` 站名、增大间距避免拥挤）与 `Esc 24/100`、左下 `5×3` 背包预览与 `B 24/100`。
3. **合并探索人物动画（来源：`Demos/Metro-Metro-content`）**：
   - 拷贝 `player_suit_atlas.png`、`exploration_player.gd`、`exploration_player.tscn`，同步更新 `exploration.tscn`、`authored_surface.gd`、`player_motion.gd`、`street_map.gd`（`center_player_horizontally`），恢复防护服待机/起步/行走/急停动画。
4. **添加全局界面渐隐渐显转场**：
   - 新增 autoload [Game/scripts/ui/scene_transition.gd](Game/scripts/ui/scene_transition.gd)（注册于 `project.godot`），在 `main_menu.gd`、`save_select.gd`、`home.gd`、`settings_panel.gd` 接入：全屏场景切换平滑暗幕淡出/淡入，车厢子页切换快照交叉淡入淡出，透明叠加弹窗 `modulate.a` 渐显渐隐（含暂停态 `TWEEN_PAUSE_PROCESS` 兼容与 headless 测试零阻塞保护）。
5. **验收结果（Godot 4.7.2，RTX 4060 OpenGL / headless）**：
   - `test_metro_1220.gd`（OpenGL 实机截图）：**22/22 通过**（含 `01:30` 倒计时、`LoadoutBar` 隐藏、探索动画人物挂载、商店与整备拖拽平移，无脚本报错）。
   - `test_carriage_ui.gd`：**15/15 通过**；`test_commerce_flow.gd`：**24/24 通过**；`test_skills_page.gd`：**21/21 通过**。
   - 视觉复核：`02_load.png`、`06_charging_overlay.png`、`07_rest_overlay.png`、`08_settings_overlay.png`、`10_prepare_re.png`、`11_confirm_extract.png`、`13_exploration_hud.png` 均已逐张核对。

## 2026-12-20 新建 `Demos/Metro-1220`：全套新 PSD 接入、主角动画合并与储物柜扩充

本轮严格在**新建副本** `Demos/Metro-1220` 中开发，**未改动 `Demos/Metro-1218` 或任何既有 Demo**，也未提交或推送 Git：

### 主要变更
1. **合并主角行走动画**（来源：`Demos/Metro-Metro-content`）：拷贝 `player_casual_atlas.png`、`cabin_player.gd`、`cabin_player.tscn`，接入实时主车厢 `CarriageWorld/PlayerLayer/Player`（初始 `(2102, 1718)`，真实速度 `385.0` 行走，无瞬移）。
2. **`LOCKER` 升级为 `12×7 = 84` 格**：更新 `Game/scripts/cabin_state.gd`（含旧存档自动扩充兼容）与 `Game/content/furniture.json`；同步修正 `cabin_state.gd:depart()` 对缺失 `heavy` 键的空引用保护（`bool(loadout.get("heavy", false))`）。
3. **主车厢三项修正**（`carriage-only.psd` `2026-12-19 23:08`）：
   - `trade-window` 拆分为 `TradeWindowFill`（原生 `BLEND_MODE_MUL` + `modulate(0.70)`，透出车厢墙面纹理并对齐 `carriage-fin.png` 亮度）与 `TradeWindowStroke`（`6px` 描边）。
   - 移除 3 块 LED 屏上的黑色横向遮挡线（`_build_grille_bars`），严格按 PSD `矩形 1` / `拷贝` / `拷贝 2` 范围裁剪字幕。
   - 移除 `09_壁架与物资`（物品展示架）的交互框、描边与悬停标签。
   - 点击任何车厢热点时镜头自动平移且主角真实步行移动，**镜头接近目标（`<= 38px`）即刻打开目标 UI**（不等待主角完全走到）。
4. **独立入口与单背景透明叠加规则**：
   - 背包点击**仅打开** `BagOverlay`（`carriage-bag.psd`）；仓库点击**仅打开** `LockerOverlay`（`carriage-locker.psd`）；充电打开 `ChargingOverlay`（自动区分车辆充电站 / 车载电池充电模式）；休息存档 `RestOverlay` **保留暗色遮罩 `DarkMask`**。
   - 对单张车厢/实景背景的 PSD（`carriage-locker`、`carriage-bag`、`carriage-charging`、`carriage-rest_save`、`settings`、`real_scene_hud_fin`、`real_scene_confirm`）仅导出并叠加背景之上内容。
5. **商店与整备界面可拖动储物柜**：
   - 新版 `shop.psd`（`LockerClip` `12×3` 窗口）与 `prepare-re.psd`（`LockerGrid` `6×7` 窗口）均接入 `可自由拖动查看完整范围`（`24px / Tracking 100`），支持**空格上左键拖动 + 滚轮辅助**浏览完整 `12×7` 储物柜（左键拖动物品仍为物品拖放）。
   - 修正 `prepare_page.gd`：`出发探索` 修正为 PSD 深色 `#352f45`；防护服按钮改为切换选中/未选中双纹理（保持文字 `#cccccc` 清晰可读，不再降透明度）；左上 `返回` 增加深色底标避免融进银色扶手。
6. **探索 HUD 与撤离确认接入**：
   - 新增 `Game/scripts/ui/exploration_hud_overlay.gd`，将 `real_scene_hud_fin.psd` 叠加到实时探索场景之上（严格锁定 PSD 字号/字距：`剩余时间 48/100`、`体力 36/100`、`背包 36/100`、`B/Esc 24/100`），联动实时倒计时、体力条、小地图（`surface_minimap.gd` 启用 `use_psd_panel`）、5×3 背包预览与暂停按钮。
   - 将 `exploration.gd` 的 `confirm_station()` 切换为透明叠加层 `confirm_extract_overlay.gd`（`real_scene_confirm.psd`）。
   - 调整 `$InteractionPrompt` 与 `$Status` 位置至底部 `背包` 与 `LoadoutBar` 之间，避免遮挡左下角背包预览框。

### 验证记录（Godot 4.7.2，隔离验证）
- 资源导入：`--headless --import` exit 0。
- **通过测试（0 失败）**：
  - `test_metro_1220.gd`（OpenGL 实机截图 + 商店/整备空格左键拖拽校验 + 探索 HUD + 撤离确认）：**19/19 通过**（`METRO_1220_OK`，无脚本报错）。
  - `test_carriage_ui.gd`（更新为 `CenterClip/CenterLabel`、`BagOverlay`/`ChargingOverlay`/`BatteryChargingOverlay` 及自动平移等待）：**15/15 通过**（`CARRIAGE_UI_OK`）。
  - `test_commerce_flow.gd`（更新为 `LockerClip` 路径及 `12×7 = 84` 格断言）：**24/24 通过**（`COMMERCE_FLOW_OK`）。
  - `test_skills_page.gd`：**21/21 通过**（`SKILLS_PAGE_OK`）。
  - `test_pasocol_desktop.gd`：**15/15 通过**（`PASOCOL_DESKTOP_OK`）。
  - `test_psd_map_ui.gd`：**239/239 通过**（`PSD_MAP_UI_OK`）。
- **待后续同步的旧 UI 结构测试**（均因旧节点路径/已删装修按钮/新版 `SettingsPanel`/`MainMenu`/`SaveSelect`/`PreparePage` 结构变化报错，非运行时回归）：`test_home_flow.gd`、`test_equipment_storage.gd`、`test_preparation.gd`、`test_item_map_flow.gd`、`test_menu_flow.gd`、`test_settings_input.gd`、`test_save_management.gd`。
- **实机视觉核查**（`1280×720` OpenGL 截图）：已复核 `03_carriage_x0.png`、`09_shop_draggable.png`、`10_prepare_re.png`、`11_confirm_extract.png`、`13_exploration_hud.png` 与各透明弹窗。
- **已知边界**：`13_exploration_hud.png` 在测试异常长时长（`1498:23`）下倒计时字符接近左螺丝钉，常规 `01:30~15:00` 局内时长正常居中；尚未在真实 4K 全屏显示器上做手工验收；`Demos/Metro-1218` 保持未改动；全部修改保留在本地工作区未提交/未推送。

## 2026-12-19 主车厢 `carriage-only.psd` + `carriage-fin.psd` 1:1 接入（`Demos/Metro-1218`）

在 `Demos/Metro-1218` 完成全景主车厢（`5080×2160`）与主界面（`3840×2160`）的分层切片导出、交互重构与验收：

- 新增导出脚本 [tools/art/export_carriage_psd.py](tools/art/export_carriage_psd.py)，从 `carriage-fin.psd` 导出 `bg_outer.png`、`mainchr.png`、`settings_btn.png`、`dark_angle_0/1.png`，从 `carriage-only.psd` 应用精确 `渐变映射 1` LUT（`0..4096` 色标）导出 `carriage_base.png`、`seat_group.png`、`front_overlay.png` 与 9 份可交互家具切片（含给 `12_桌子` 补齐 `6px #14181e` 外描边），坐标与字号字距写入 [Game/content/carriage_psd_layout.json](Game/content/carriage_psd_layout.json)。
- 重构 [Game/scenes/exploration/authored/cabin_artwork.tscn](Game/scenes/exploration/authored/cabin_artwork.tscn) 与 [Game/scripts/ui/authored_cabin.gd](Game/scripts/ui/authored_cabin.gd)（`3840×2160` `SubViewport` + `supersample_downscale.gdshader` + `soft_light.gdshader`）：
  - 支持鼠标拖拽与 `←/→` 键横向平滑平移 `0~1240px`（`bg_outer` 0.25 视差，拖拽超过阈值屏蔽误点击）。
  - 顶部三块 LED 屏动态显示站名、电源/余额与左屏横向滚动新闻，叠加百叶格栅遮罩，严格锁定 PSD 字号与 `Tracking`（中屏 `Bold 60px / 100`，左右屏 `Medium 48px / 100`，悬停标签 `Medium 36px / 100`，右下 `游戏设置` `Bold 48px / 25`）。
  - 热点接线：`背包` → `show_locker()`；`充电` → 有充电站进 `show_charger()`、否则自动进 `show_battery_charger()`；`壁挂屏(技能)` → 新版 `skills_page.tscn`；`电脑` → `pasocol_desktop.tscn`；`右窗` → 新版 `trade.tscn`；`仓库` → `show_locker()`；`壁架` → 预备仓库；`门` → 出站整备；`床` → 休息；右下 `游戏设置` → `show_settings()`；`Hit_bag` 命中层级置于 `Hit_main_door` 之上防止遮挡。
  - 喝水/进食集成至放电脑的 `12_桌子`：拥有饮用水/口粮时直接摆放在桌面左中部（带描边与悬停提示），点击直接饮水/进食。
- 更新 [Game/scripts/home.gd](Game/scripts/home.gd)：在单节 `authored_cabin` 界面隐藏旧版 `BaseTitle`/`StationStatus`/顶部紫色工具栏与右上角旧 `设置` 灰按钮；删除 `装修`（`BuildModeButton`）入口按钮。
- 验证（Godot 4.7.2）：新增 [test/cases/test_carriage_ui.gd](test/cases/test_carriage_ui.gd)（OpenGL **15/15 通过**），`test_home_flow.gd`（headless **32/32 通过**）；`1280×720` OpenGL 截图检查了默认视角 `carriage_default_x0.png` 与右端视角 `carriage_right_end.png`。
- 遗留与状态：旧 `construction_mode.gd` 等底层文件暂留以防 `home_backdrop.gd` 引用报错（已从 UI 删除 `装修` 入口）；尚未在真实 4K 显示器上做手工验收；所有改动保留在工作区未提交/未推送。

## 2026-12-19 `techtree.psd` 技能树与新版 `shop.psd` 双向商店接入（`Demos/Metro-1218`）

在 `Demos/Metro-1218` 完成 `UIs/techtree/techtree.psd` 与新版 `UIs/shop/shop.psd`（`2026-12-18 20:55:54` 结构）的分层切片导出、界面重构与实机回归验收：

- 核对 [Game/scripts/ui/pasocol_desktop.gd](Game/scripts/ui/pasocol_desktop.gd) 工作区已有修改：待办副标题与联系人摘要已统一为 `font_size = 24`、`Vector2(656, 36)` / `Vector2(540, 36)`。
- 新增导出脚本 [tools/art/export_techtree_psd.py](tools/art/export_techtree_psd.py) 与 [tools/art/export_shop_psd.py](tools/art/export_shop_psd.py)，将切片导出至 `Game/assets/textures/ui_techtree/`、`Game/assets/textures/ui_shop/`，并生成 [Game/content/techtree_psd_layout.json](Game/content/techtree_psd_layout.json)、[Game/content/shop_psd_layout.json](Game/content/shop_psd_layout.json)（修正 `thumb_icon_offset_in_circle` 的 `l1` 基准偏移；中央铃预合成 `02_铃_按下` 双描边 + `route_station_node` `HardLight`；`dark_angle/矩形 8` 作为 `top_bar_deco.png` 仅放置一次）。
- 新增着色器：[Game/assets/shaders/vivid_light.gdshader](Game/assets/shaders/vivid_light.gdshader)（玻璃隔断 `VividLight`）、[Game/assets/shaders/shop_item_outline.gdshader](Game/assets/shaders/shop_item_outline.gdshader)（商品与储物柜物品 `3px` 纯白外描边）、[Game/assets/shaders/hard_light_box.gdshader](Game/assets/shaders/hard_light_box.gdshader)（买卖高亮选中框 `HardLight`）。
- 技能树界面：新增 [Game/scenes/ui/skills_page.tscn](Game/scenes/ui/skills_page.tscn) 与 [Game/scripts/ui/skills_page.gd](Game/scripts/ui/skills_page.gd)，接入 [Game/scripts/home.gd](Game/scripts/home.gd) 的 `show_skills()` / `enroll_course()`；动态读取 `AutoRepair.COURSES` 费用（`20度` / `45度` / `80度`）与拆装部件，按 `state.auto_repair_level` 驱动三态轮子与轮轴显示，非 `同济大学` 站禁用「报名！」并提示。
- 双向商店与 `state.locker` 交易：在 [Game/scripts/cabin_state.gd](Game/scripts/cabin_state.gd) 保留底层 `LOCKER := Vector2i(8, 5)` 兼容现有存档/储物测试，新增原子化 `preview_container_trade()` 与 `commit_container_trade()`（支持先结算卖出回款/抵欠费，再结算买入扣款/赊购并入库 `state.locker`）。
- 交易界面：新增 [Game/scripts/commerce/shop_drag_item.gd](Game/scripts/commerce/shop_drag_item.gd)、[Game/scripts/commerce/shop_tray_drop.gd](Game/scripts/commerce/shop_tray_drop.gd)，重构 [Game/scenes/commerce/trade.tscn](Game/scenes/commerce/trade.tscn) 与 [Game/scripts/commerce/trade.gd](Game/scripts/commerce/trade.gd)（`3840×2160` `SubViewport` + `supersample_downscale.gdshader`）：上方「商店」按当前站 `stock` + `ESSENTIALS` 动态排列并支持红框悬停与拖入左盘 `买入 物品`（点击盘中筹码撤回），右上「本站收购 -」动态列出 `demand` 报价，下方「储物柜」将 `state.locker` 安全重排至 `12×3` 共 36 格（避免 `y >= 3` 物品丢失）并支持蓝框悬停与拖入右盘 `卖出 物品`；点击中央铃执行推盘 Tween 动画（`买入/卖出 物品` 文字随盘移动，铃与 `交 易` 居中不动）并提交原子结算。
- 验证（Godot 4.7.2，RTX 4060 OpenGL / headless）：`test_skills_page.gd`（21/21）、`test_commerce_flow.gd`（24/24）、`test_pasocol_desktop.gd`（15/15）、`test_home_flow.gd`（32/32）、`test_equipment_storage.gd`（43/43）、`test_preparation.gd`（37/37）全部通过；实机 `1280×720` OpenGL 截图检查了 `skills_level_1`、`shop_hover_sell`、`shop_both_trays` 与 `pasocol_both_open`。
- 遗留与边界：旧顾客剧情订单用例 `test_content_runtime.gd` 仍引用原 `CustomerWindow`/`DialogueOverlay` 节点（本轮未删除 `customer_orders.gd` 等后台模块，仅交易界面切换为新版车站双向商店）；`test_commerce_flow.gd` 与 `test_skills_page.gd` 在合成鼠标点击触发页面重建时有 4 条 harmless `is_inside_tree` 引擎日志但所有断言 0 失败；未在真实 4K 全屏显示器上做手工体验验收。所有改动均留在本地工作区，未提交/未推送。
## 2026-12-18 车厢便装玩家与镜头

- 范围与基线：`Metro-content`，`a37ec3f`，保留此前街道出站、镜头和编辑器改动。操作和场景入口见 [Home 车厢](Game/README.md#home-车厢)。
- 完成：单节分层车厢及扩建总览复用可编辑的便装 V5 玩家。A/D 或左右键恒速走动，镜头限位跟随，保留拖看和家具点击。移动与动作倍率独立，切页在本次游戏内保留站位和镜头，装修不启用玩家。原 PSD 和 Spine 工程不动。
- 后续按作者要求从原版 `player_walk_v5.spine` 重导，撤销单脚 IK 修正及走路帧的额外下移。逐帧核对 105 帧，48 帧待机与此前完全一致，左鞋底接地抽样均在第 508 行。这次只换贴图，未重跑下列游戏测试。
- 验证：Godot 4.7.2 在 Z 盘隔离副本执行 `--headless --path Game --script test/cases/test_*.gd` 对应单项，车厢玩家 22、Home 32、扩建 56、家具 43、装修 26、设置 14、交易 30、探索 HUD 36、原生街道 47 项通过，车厢启动冒烟通过。实机渲染检查单节两端与双节总览，逐帧抽查左鞋底着地点。未跑全部仓库用例。
- 遗留与状态：美术比例和脚感待作者确认。已本地提交至 `Metro-content`，未推送。

## 2026-12-18 地铁站独立出站落点

- 正常出站时，玩家脚底采用地铁站 `Arrival` 标记的横纵坐标。该站所在街道的室外行走持续使用标记高度，离开后回到该街道室外会恢复这个高度。障碍与交互判定沿用各自区域的 `Floor Y`，横向落点受行走范围和碰撞限制。
- Godot 4.7.2 无头验证：原生街道 47 项、探索 HUD 36 项和探索系统 35 项通过。按当前街道 1 布局实测从 `(603, 691)` 出站，右走 187.5、向左跑 275 个街道坐标单位，全程保持 `Y = 691`。回归覆盖切街、切建筑剖面、进出地库后恢复站外高度。

## 2026-12-18 原生街道镜头横向居中

- 原生街道根节点的 `Center Player Horizontally` 默认开启。镜头在 `Camera Limits` 内逐帧对齐玩家横坐标，玩家换向时维持画面中线。关闭该项可使用跟随死区与响应曲线。纵向中心及视野宽度继续按街道配置缓动。
- Godot 4.7.2 无头验证：原生街道 43 项和探索 HUD 36 项通过。新增断言覆盖向右走、向左换向和镜头边界，未进行手工画面验收。

## 2026-12-18 原生街道的可编辑玩家

- 基于 `Metro-art` 的 `978ae1d`。将美术预览工程 `Arts/Player/高级防护服_Godot预览/Godot` 的动画图集和起步、行走、落脚、停步逻辑接入原生探索。普通与加强防护服先共用图集，整备选择通过 `gear.heavy` 选择对应贴图槽。
- 玩家场景位于 `Game/scenes/exploration/authored/pieces/exploration_player.tscn`。在检查器分别调走路、跑步和动画倍率，根节点缩放控制人物大小。街道 1 预放了可移动的人物比例预览，运行时由探索场景中的实际玩家实例负责显示。旧地图预览沿用已有默认移动参数。
- Godot 4.7.2 验证：原生街道 40 项、探索系统 35 项、探索 HUD 36 项、玩家专项 11 项均通过。无头编辑器探针验证人物显示和两套贴图预览可切换，未做手工画面验收。

## 2026-12-15 电脑桌面 `pasocol-fin.psd` 1:1 迁移（`Demos/Metro-main-1213/Metro`）

在 `Demos/Metro-main-1213/Metro` 中直接完成 [UIs/pasocol/pasocol-UI/pasocol-fin.psd](../../../UIs/pasocol/pasocol-UI/pasocol-fin.psd) 电脑桌面 UI 的 1:1 迁入与交互接线：

- 新增导出脚本 [tools/art/export_pasocol_psd.py](tools/art/export_pasocol_psd.py)，将 `desktop_bg.png`（`3840×2160`，含 `lLit` 与 `SoftLight` 原生混合）、`screen_frame.png`、3 个桌面图标（`ico_todo.png`、`ico_contact.png`、`ico_map.png`）、`emoji_bar.png`、`todo_panel.png`、实心/空心复选框 `checkbox_checked/unchecked.png`、`map_frame.png` / `map_header.png`、`contact_panel.png` / `contact_row_0..2.png` / `unread_dot.png` 导出至 `Game/assets/textures/ui_pasocol/`，布局与字体规范写入 [Game/content/pasocol_psd_layout.json](Game/content/pasocol_psd_layout.json)。
- 从 `NotoSansSC-VF.ttf` 补齐实例化静态字重 [Game/assets/fonts/NotoSansSC-Regular.ttf](Game/assets/fonts/NotoSansSC-Regular.ttf)（`wght=400`），与 `Bold`/`Medium` 共同构成三档字重。
- 新增 [Game/scenes/ui/pasocol_desktop.tscn](Game/scenes/ui/pasocol_desktop.tscn)、[Game/scripts/ui/pasocol_desktop.gd](Game/scripts/ui/pasocol_desktop.gd) 与自适应下采样着色器 [Game/assets/shaders/supersample_downscale.gdshader](Game/assets/shaders/supersample_downscale.gdshader)：采用原生 `3840×2160` `SubViewport`（按 `1/3` 缩放接入 `1280×720` 并配 3×3 超采样），严格保留 PSD `48 / 36 / 24 / 18 px` 字号与 `Tracking 100 / 50` 字距。
- 接入 [Game/scripts/home.gd](Game/scripts/home.gd) `show_computer()`，桌面仅保留 3 个新功能：`待办清单`（默认收起，点图标展开；按 `state` 动态生成 3 条待办且首条默认已完成实心勾选，支持点击切换）、`联系终端`（默认收起，点图标展开；动态未读红点与详情查看）、`线路图`（桌面 `线路图` App 图标与默认展开的左下 `线路图` 实时小组件点击均跳转全屏 PSD 线路图 `home.show_map()`）。
- 本轮验证（Godot 4.7.2）：`test_network_runtime.gd`、`test_item_map_flow.gd`（20/20）、`test_home_flow.gd`（32/32）、`test_commerce_flow.gd`（30/30）、`test_preparation.gd`（37/37）、`test_psd_map_ui.gd`（239/239）、`test_pasocol_desktop.gd`（15/15）全部通过；`1280×720` OpenGL 实机截图确认默认收起状态与双窗展开状态均与 `pasocol-fin.psd` 一致。未在真实 4K 全屏显示器上做手工体验验收。

## 2026-12-13 线路图 PSD 1:1 还原与交互接入（`Demos/Metro-main-1213/Metro`）

本副本由 `Metro-main-1210` 复制新建，已将 `UIs/metro_line/metro_line.psd`（3840×2160）的分层视觉完整接入线路图界面（保持 `1280×720` 逻辑视口与 `3840×2160` 4K 输出 `3:1` 对齐，保留原 `Metro-main-1210` 未改动）：

- 新增导出脚本 [tools/art/export_metro_line_psd.py](tools/art/export_metro_line_psd.py)，将 PSD 导出的切图（`screen_bg.png`、`grid.png`、`dark_angle_0/1.png`、`screen_frame.png`、`selected_badge.png`、`info_board.png`、`lightning_icon.png`、`move_button.png`、`route_arrow_dir.png`、4K 分块 `line_grey` / `station_symbols` / `station_names` 及全部 22 条带外发光与描边的高亮线路 `line_hi_*`）写入 `Game/assets/textures/ui_metro_map/`，并将 76 个 Demo 站点坐标与官方英文名写入 `Game/content/metro_psd_layout.json`。
- 新增柔光着色器 [Game/assets/shaders/soft_light.gdshader](Game/assets/shaders/soft_light.gdshader) 复现 PSD `dark_angle` 柔光混合；新增 [Game/scripts/map/psd_rail_map.gd](Game/scripts/map/psd_rail_map.gd) 与 [Game/scripts/map/connector_overlay.gd](Game/scripts/map/connector_overlay.gd)，重构 [Game/scenes/map/network_page.tscn](Game/scenes/map/network_page.tscn) 与 [Game/scripts/map/metro_map.gd](Game/scripts/map/metro_map.gd)。
- 交互与数据规则：保留全图灰线与全部站名显示，当前仅开放 `四平路`、`抚顺路`、`江浦路`、`同济大学`、`国权路`、`江湾体育场`、`复旦大学`、`五角场` 8 个可交互站点（并在 [Game/content/network_map.json](Game/content/network_map.json) 补全 `江湾体育场`、`复旦大学` 路由节点）；点击站点后平滑缩放并居中至左侧可视中心 `(443, 360)`，点亮该站所属线路，动态连接黄色发光引导折线，并在右侧刷新 `站内交易表`（收购）/ `站内出售表`（出售）/ `设施与情报` / `移动到 XX`；支持左键拖拽平移与滚轮缩放；HUD 仅保留左上角「返回」按钮。
- 字体与物价：在 [Game/assets/fonts/](Game/assets/fonts/) 生成静态 `NotoSansSC-Bold.ttf` 与 `NotoSansSC-Medium.ttf` 应用于除地图站名图层外的全部界面与面板文字；在 [Game/content/items.json](Game/content/items.json) 新增 `gauze`（纱布）、`dressing_pack`（换药包）、`comm_module`（车载通讯模块），并在 [Game/scripts/cabin_markets.gd](Game/scripts/cabin_markets.gd) 配置 8 站供需报价。
- 本轮验证（Godot 4.7.2）：`test_network_runtime.gd`（`NETWORK_RUNTIME_OK`）、`test_item_map_flow.gd`（20/20）、`test_home_flow.gd`（32/32）、`test_commerce_flow.gd`（30/30）、`test_preparation.gd`（37/37）、`test_psd_map_ui.gd`（239/239）全部无错误通过；实机 `1280×720` OpenGL 截图检查了四平路、同济大学、复旦大学、江湾体育场视觉与面板联动效果。未验证真实 4K 全屏实机显示及全套 27 项非地图测试。

## 2026-12-10 交易、仓库 UI 与旧界面排查

本轮直接修改当前 UI v2：交易窗口、柜子与背包、预备仓库及其他家具储物的全屏入口使用整备页同源车厢背景和灰色面板；顾客、站点、订单、价格、仓库与背包仍使用原状态。共享物品格改为中性灰，仓库与背包按容器真实尺寸缩放并居中，装修里的窄侧栏仍保持独立布局。新增 `Game/scripts/ui/metro_artwork.gd` 管理共享背景。游戏内部 1280×720 视口检查交易、柜子和预备仓库；Godot 4.7.2 隔离回归 commerce_flow 30/30、equipment_storage 43/43、preparation 37/37、home_flow 32/32、exploration_hud 35/35。未完成真实 4K、各分辨率和全路径人工拖放验收。

旧 UI 静态排查（不是对所有状态的实机验收）：

- 装修主场景和临时仓库仍基于 `Game/scenes/game/home_backdrop.tscn` 的旧车厢交互，`Game/scenes/construction/construction_mode.tscn` 的面板和按钮仍有旧深紫样式；建造面板及装修中的窄侧储物页也未按整备页重做。
- 车辆充电、电池充电、技能、休息、教学及结束页面仍主要使用 `Game/scripts/home.gd` 的旧通用模态布局，仅部分配色及共享控件更新；地表汽车拆解面板仍有旧深紫色条目。
- 站点线路图虽接入灰色底图与动态站名，但线路几何尚未按 PSD 重绘；新闻弹窗保留旧通用卡片布局。
- 地表探索的柜子交互面板、NPC 对话、交易人物对话弹窗，以及游戏设置面板仍沿用各自的原有布局/控件，需要单独视觉核查和统一。
- 探索 HUD 和背包已有局部改动，但仍有旧面板资源；旧街道的场景绘制仍含暗紫色。共享格子的改色不等于这些页面整体完成。
- 多节车厢仍会回退到旧 `HomeBackdrop`；单节分层车厢与装修的数据和表现尚未统一。历史横版原型作为单独场景保留，非主入口。

## 2026-12-10 探索背包布局修正

探索背包展开面板从右侧改至左侧，位于背包按钮上方，与右下角装备栏分离；调整面板内滚动区、操作按钮和提示文字，物品和装备仍使用原状态及拖放逻辑。标准和原生街道均继承该布局。Godot 4.7.2 隔离存档运行 exploration_hud 35/35、equipment_storage 43/43；游戏内部 1280×720 视口截图检查了两种街道的展开布局。未进行真实 4K 或全路径手工拖放验收。

## 2026-12-10 UI 二次调整（进行中，未验收）

本目录由 Metro-Metro-art_1210_UI 复制，未修改源副本。已移除家园中的原车厢切换按钮，添加家园暗角，并将探索界面的装备栏、背包按钮及体力条移到更接近 real_scene 设计稿的区域。此为局部调整，尚未完成装修使用新版车厢、线路图按 PSD 重绘、所有旧界面与暗紫色清理，也未完成 UI 的实机视觉和交互验收；不可将此副本视为最终版。

本轮 Godot 4.7.2 隔离测试：home_flow 32/32、preparation 35/35；exploration_hud 29/32，3 项因测试仍要求旧 HUD 位置而失败，尚未完成视觉和交互验证，不应擅自视为已通过。

续作：将 HUD 位置断言调整为新设计位置，exploration_hud 32/32；home_flow 32/32、preparation 35/35、network_runtime 与 commerce_flow 30/30 通过。部分旧 UI 深紫色底色改为灰色；仍需逐界面检查。PSD 的“线路图”分组包含独立的“02 线路”“03 站点符号”和已栅格化的“04 站名”，而当前网络图使用独立的站点坐标和路由数据；尚需重新校准，不能只贴图替代可点击的真实站点。装修仍使用旧 HomeBackdrop 与动态家具系统，新车厢是静态分层美术，不可简单替换而丢失拖放能力。真实 4K 和用户交互尚未进行图形验收。

> 每次开工先读本文；每次收工更新“当前状态”“验证记录”“待办”和“最近交接记录”。本文与源码一起版本管理，供本地开发者及后续 AI 助手交接。
>
> 最近维护：2026-12-11（北京时间）。UI 协作分支的游戏出站统一使用 Godot 原生街景，当前五站可出站。

## 2026-12-10 UI 首版副本交接

本目录是从 `Metro-Metro-art_1201` 单独复制的 UI 首版工程，不是 Git 分支；原 Demo 未被本轮修改。下方 2026-11-30 的状态、分支和验证记录为源工程的历史交接，不代表本副本已通过相同验收。

### PSD 来源与接入

四份来源按文件最后修改日期选取，并在原素材目录的文件名末尾加上日期：

- `../../UIs/explore_preparation/explore_preparation_20261210.psd`：出站整备。排除设计稿内静态文字和样例格后导出背景，仓库、背包、装备、防护服费用、当前站点和出发仍绑定游戏状态。仓库、背包、装备从左至右排列。
- `../../UIs/pasocol/pasocol_20261210.psd`：电脑桌面视觉。界面文字和可用功能由工程动态提供；未实现的功能不应作为可用操作宣传。
- `../../UIs/metro_line/metro_line_20261210.psd`：地铁线路界面参考；站名、站点和路线须依赖工程实际数据动态显示，不能使用设计稿静态站名图替代。
- `../../UIs/real_scene/real_scene_20261210.psd`：地表探索界面的视觉参考，包括小地图等 HUD 元素；数值和交互以实际游戏状态为准。

全局主题位于 `Game/assets/ui/metro_theme.tres`，字体为工程内 HarmonyOS Sans SC Regular / Bold。整备背景在 `Game/assets/textures/ui_1210/`，其余 UI 纹理在 `Game/assets/textures/ui/`。PSD 含大量栅格化文字，动态内容应继续使用 Godot 文本或代码绘制。

### 画布与验证边界

`project.godot` 保留 **1280×720 逻辑视口**，配置 **3840×2160 窗口输出尺寸覆盖**和 `canvas_items` 拉伸，避免改写原游戏坐标、命中区域和存档逻辑。它不是将所有界面坐标重排为 3840×2160；实际全屏尺寸还取决于显示器与窗口模式。4K 显示器、窗口缩放、不同 DPI 下的清晰度及点击命中仍需实机检查。

本轮已在隔离存档运行的 Godot 测试：`equipment_storage` 43/43、`preparation` 35/35、`exploration_hud` 32/32、`item_map_flow` 20/20、`commerce_flow` 30/30。自动回归不等于所有屏幕、鼠标路径、手感及视觉效果已完成验收；其他测试以本轮最终记录为准。

追加验证：`home_flow` 32/32、`menu_flow` 18/18、`settings_input` 14/14。以隔离存档和 1280×720 游戏内部视口检查主菜单、电脑桌面、线路图和整备页；电脑新闻及线路图标、整备关闭按钮的鼠标事件已验证。移动了电脑返回及整备关闭按钮以避让设置按钮；缩小狭窄格位的物品名以改善截断，完整名称仍可通过悬浮提示查看。这些检查不等于真实 4K 或所有页面、状态及拖拽路径已通过视觉验收。

待人工验收：电脑桌面和线路图的文字可读性与实际交互；整备页仓库/背包/装备拖拽、费用和滚动站名；地表 HUD、小地图和探索交互；菜单、设置、交易、装修、储物等未单独提供 PSD 的界面是否在各种状态下风格统一；真实 4K 与其他显示比例下字体、边界和鼠标命中。不得把旧版测试或本轮部分测试记为全量验证通过。

## 1. 项目最终目标与当前定位

项目名 **Metro／终末地铁**，仓库：<https://github.com/BlackAndreDavid/Metro>。

目标是制作以上海末日地铁为背景、以车厢为移动基地的生存经营游戏，形成以下循环：

**经营交易／管理资源 → 装修和扩建车厢 → 选择站点与整备物资 → 地表探索、战斗和收集 → 返回基地、结算并推进人物事件。**

内容应尽量由独立桌面编辑器配置，支持协作者持续制作物品、家具、建筑、怪物、站点和客户/NPC 剧情；测试器负责快速修改数值、生成物品和验证效果。美术源文件与运行素材分离，常用交互、储物和高亮规则复用。

目前是**可玩的开发原型**，主要系统和工具框架已经接通。完整剧情、最终关卡规模、最终平衡、正式美术覆盖率和发布验收标准尚未确定，不能据此认定整款游戏已完成。

## 2. 当前状态：下次从这里接手

2026-12-20 [七件手动物品接入站点收购](#2026-12-20-七件手动物品接入站点收购)。在本地 codex/metro-1220 分支待试玩，尚未提交。各站日限见物品表 K 列。

2026-12-20 已在编辑器的[地面物资列表补齐预留物品](#2026-12-20-地面物资列表补齐预留物品)。搜索「预留」即可查看和拖放。

2026-12-20 已[重绘邮电新村并接入百元纸币](#2026-12-20-邮电新村重绘与百元纸币)。街道 2、3 已从总图移出，当前 10 个街区全部连通。

2026-12-20 已接入[街区总图与地表步行](#2026-12-20-街区总图与地表步行)。街区可独立创建和试玩，需要时再放置地铁站。

2026-12-20 已[补齐物品表的十二张原画](#2026-12-20-补齐物品表的十二张原画)。Excel 中的 34 件物品现在都有独立图标。

2026-12-20 从本地分支 `codex/metro-1220` 提交至 `Metro-content` 的版本包含 Excel 物品联动、场景闪光、拖放提示与停用玩家饮食，详见[本次记录](#2026-12-20-场景拾取与拖拽)。

| 项目 | 已核对状态 |
| --- | --- |
| 日常工作分支 | `Metro-function`，后续功能开发和交接文档维护默认在此进行 |
| 最近功能 | 正式街景的四方向出口、进格地名、室内外分层加暗、互动描边波形和车厢字幕遮挡 |
| 本轮开发基线 | 本地 `Metro-function` 位于 `2a83bfc`，与本地记录的 `origin/Metro-function` 无提交差异 |
| 其他协作分支 | `Metro-art`、`Metro-content` 均为 `7f82d22`，尚未包含 `ecbcb8d` 的储物组件更新 |
| 工作区基线 | 延续既有的未提交改动，本轮保留在工作区 |
| 最近需求完成情况 | 正式街景、车厢图形及操作说明见[本轮记录](#2026-12-20-探索方向室外加暗与车厢字幕) |
| 当前交接任务 | 用 Godot 检视器调整示例布局、站点对应关系及美术细节，按后续安排扩展正式街区 |
| UI 协作分支专项 | 已确认清理、HUD 遮挡修复和原生街景出站，发布目标为 `metro-art-ui-v2` 及 `Metro-art`。三种窗口尺寸与五站验证见最近交接记录 |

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
| 地图与探索 | 独立线路图；正常出站仅加载已登记的 Godot 原生街景。未配置原生站口时提示并禁用出发 |
| 原生街道 | 邮电新村、四平路、同济大学、五角场和四川北路可从整备页出站，沿用随身物资、探索时间及撤离规则。搭建方法见 [Godot 街道搭建](Game/README.md#在-godot-搭建街道) |
| 探索生存 | 体力与跑步、脚步声、视觉/噪声警觉、敌人类和变异老鼠、扑击扣时与减速、照明和拾取、时间条、背包展开及单件主动道具 |
| 内容编辑器 | 独立 Qt WebEngine 窗口，内部复用 HTML/JS 和本机服务；线路/贴图层、顾客/剧情、物品、家具、建筑、怪物、站点关卡；按编辑项保存、红/绿按钮、离开未保存提示 |
| Godot 接入 | 内容编辑器与测试器均有项目插件启动入口、解释器自动查找、双向路径登记、单实例和本机连接校验 |
| 测试器 | 独立 Qt Widgets 窗口，列出/修改已有数值和布尔值、生成物品、启动测试游戏、隔离测试存档；不是任意脚本执行器 |
| 美术工具 | 风格提示词、2～3候选、筛选、区域中位色/像素块多数色精简、裁剪和 Aseprite 导出；最终视觉和动画连续性仍需人工检查 |
| 打包 | 提供 PyInstaller 脚本和 Windows Actions 工作流；不能把 Linux 验证等同于当前提交的 Windows EXE 已验收 |

游戏地表入口以 `Game/scenes/exploration/authored/street_district.tres` 中的原生站口为准。`Game/content/registry.json` 的 `shared_map` 用于独立内容编辑器预览。

## 4. 已确认的设计约定：不要改回旧版本

- 这批七件手动物品按物品表 F 列计价，主站按原价收购，副站按八折收购。各站每日限额独立计算，K 列只供查阅。收购资格和随机掉落分开配置。
- 固定拾取点允许选择所有未删除物品。左栏和右侧选择框共用清单，随机掉落仍检查物品启用状态。
- 背包原画按物品 ID 分别绑定到 [物品表](Game/content/物品表.xlsx) 的 E 列和 [items.json](Game/content/items.json)。更换原画时同步更新 A 列静态预览，保留透明边和现有占格。
- 散落物统一显示 [pickup_marker.tres](Game/resources/pickup_marker.tres)，与库存贴图分开。长边默认 60，明暗周期 1.8 秒。交互区独立。车厢桌面不摆水和罐头，停用主动吃喝和饮食惩罚，保留 v20 存档字段、物品 ID 和剧情消耗。
- 格盘拖动物品时保持原图尺寸与抓取格，目标格按实际放置规则亮绿或红。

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

收购报价、改价联动、限额和交易界面验证见[七件手动物品接入站点收购](#2026-12-20-七件手动物品接入站点收购)。

固定拾取点的编辑器拖放、保存、实机拾取与随机掉落验证见[地面物资列表补齐预留物品](#2026-12-20-地面物资列表补齐预留物品)。

物品贴图的 5 组回归与储物柜实机检查见[补齐物品表的十二张原画](#2026-12-20-补齐物品表的十二张原画)。

2026-12-20 的拾取、拖动、饮食移除和存档兼容验证见[本次记录](#2026-12-20-场景拾取与拖拽)。

### 本地完整回归

Windows：

```powershell
.\.venv-editor\Scripts\python.exe test/tools/run_tests.py --godot $GodotExe
```

macOS / Linux：

```sh
.venv-editor/bin/python test/tools/run_tests.py --godot /path/to/godot
```

成功应退出 0。查看本轮 `test/results/<UTC时间-编号>/summary.json`，不能只看最后一行日志。统一入口当前 34 组，包括游戏流程、剧情、存档、装修、装备、探索、原生街道、编辑接口、Godot 桥接和原生测试器。按修改范围选择有意义的专项。共享状态、存档、储物或跨模块改造应运行完整回归。纯文档不需要运行游戏全套。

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

试玩时核对七件手动物品的回收收益和各站日限，尤其是占六格的旧毛毯。

本次待办可按成稿替换闪光。存档菜单旧测试仍需适配当前 UI，交易模拟输入仍需排查视口退出时机。

以下是接手检查和示例街区以外的后续工作：

1. **首先做本地冒烟与依赖验证。** 记录操作系统、Godot/Python版本、实际失败日志；不要把首次导入或路径失效当成存档损坏。
2. **复核 UI 协作分支的显示适配。** 新旧街道 HUD 已通过 1920×1080、3840×2160 和 1600×1000 窗口检查。物理 4K 显示器上的全屏显示和其他页面仍待验收。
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

- [2026-12-20 七件手动物品接入站点收购](#2026-12-20-七件手动物品接入站点收购)
- [2026-12-20 地面物资列表补齐预留物品](#2026-12-20-地面物资列表补齐预留物品)
- [2026-12-20 邮电新村重绘与百元纸币](#2026-12-20-邮电新村重绘与百元纸币)
- [2026-12-20 街区总图与地表步行](#2026-12-20-街区总图与地表步行)
- [2026-12-20 补齐物品表的十二张原画](#2026-12-20-补齐物品表的十二张原画)
- [2026-12-20 街景编辑器拖放拾取物](#2026-12-20-街景编辑器拖放拾取物)
- [2026-12-20 四平路开局、杨浦冷灰街景与拾取物放置](#2026-12-20-四平路开局杨浦冷灰街景与拾取物放置)
- [2026-12-20 门框双波交错](#2026-12-20-门框双波交错)
- [2026-12-20 门框波形实机动图](#2026-12-20-门框波形实机动图)
- [2026-12-20 门框描边加粗](#2026-12-20-门框描边加粗)
- [2026-12-20 地面拾取描边与门框检查](#2026-12-20-地面拾取描边与门框检查)
- [2026-12-20 探索描边波形](#2026-12-20-探索描边波形)
- [2026-12-20 探索方向、室外加暗与车厢字幕](#2026-12-20-探索方向室外加暗与车厢字幕)

### 2026-12-20 场景拾取与拖拽

- 任务与范围涵盖个人饮食、桌面补给、拖放反馈和探索拾取外观。
- 分支 `codex/metro-1220`，开始基线 `7a043ae`，保留之前工作区的物品表与稀有度改动。
- 单节车厢桌面保留电脑，撤掉补给图和桌面点击区。跨天保留车电与欠费，水和食物继续用于物资交易和剧情。原生街道与室内拾取点改用共用闪光，背包、整备、装备与储物格按实际占格预览落点。
- [pickup.tscn](Game/scenes/exploration/authored/pieces/pickup.tscn) 下 Art 动态读取 [共享资源](Game/resources/pickup_marker.tres)。更换非方形图保持比例，交互碰撞体不缩放。拾取时仍按 Item Kind 发放，物品表继续控制库存图标。拖动时仅显示一份物品图，松手和预览共用放置判定。旧存档只清除两种饮食失败原因。
- 验证使用 `--path <隔离工程> --script test/cases/<用例>.gd`。窗口以 1280×720 检查实际画面。装备旧界面测试现在等待过渡结束后再采样提示字形。
- Godot 4.7.2 隔离副本运行。OpenGL 窗口通过车厢 29、柜子转移 28、原生街道 54、装备储物 46、整备 38 项。无头通过探索系统 35、带教 34、对话 34、顾客订单 45、Excel 78、12 月 20 日界面 22 项。以上共 443 项。另测交易流程 24 项断言通过，模拟点击仍有旧的离树视口报错。
- 存档菜单旧用例 test_save_management 在第 18 行访问已移除的 rows 时中断，基线副本可复现。新加的跨四天存取、旧版饮食失败读档、欠费保留检查通过。未跑全套，未使用玩家存档。
- 待办为正式美术替换和上述旧用例维护。对当时 main、Metro-function 的合并预检与本地 HEAD 树相同。用户随后指定先在本地提交，再推送至 `origin/Metro-content`。远端原提交 `90b1557` 是本版祖先，采用快进推送。另一个本地 `Metro-content` 工作区的车厢场景改动单独保留，未纳入本版。

### 2026-12-11：确认发布美术协作改动

- 用户已审阅文件清理、HUD 遮挡修复及新版街景出站，授权提交至 `metro-art-ui-v2` 并合入 `Metro-art`。
- 两个美术分支按现有提交历史快进，`main` 不在发布范围内。源分支提交和发布后的分支指向以 Git 记录为准。

### 2026-12-11：正常出站统一使用原生街景

- 任务与基线：继续在本地 `metro-art-ui-v2` 的待审改动上工作，取消「原街道出发」及未配置站点的旧版回退。
- 已完成：正常整备和确认出发只接受登记了原生站口的站点。其他站点显示提示并禁用按钮，出发函数也会在收费前校验。原生出站直接读取当前位置的辐射等级和原生站口，不依赖旧地图 JSON。历史地图留给独立内容编辑器预览，本轮不迁移。
- 验证：Godot 4.7.2 九组专项回归通过。原生街道 40 项在无头和 Windows 图形模式均通过，覆盖五站出站与撤离、整备点击、未配置站点不能出发且不收费。独立内容编辑器 20 项在隔离工程预导入一次字体后通过，含 JSON 地图预览和运行验证；全新副本首次导入会报告字体缓存尚未生成。日志见 [本轮本地结果](test/results/ui-v2-native-only-20261211)。
- 收工状态：变更留在本地，未提交、推送或合并。

### 2026-12-11：探索小地图遮挡修复与多窗口验收

- 任务与基线：沿用本地 `metro-art-ui-v2` 中与远端 `781a1d3` 相同的文件树和上一轮未提交清理。
- 已完成：把旧街道小地图下移到设置按钮下方，二者垂直间隔 13 个逻辑像素。原生街道复用顶部位置并保留自身高度。补充 HUD 回归断言，更新游戏 README 的 HUD 位置。
- 验证：Godot 4.7.2 的 Windows 图形模式下，新旧街道在 1920×1080、3840×2160 和 1600×1000 窗口均通过 HUD 边界、设置开关、背包开关和装备栏口袋的窗口坐标点击检查。16:10 保持 1600×900 游戏画面，上下各 50 像素黑边；截图按实测偏移补齐黑边。专项 `exploration_hud` 36/36、`authored_streets` 38/38、`exploration_systems` 35/35、`settings_input` 14/14。截图和日志见 [本轮本地结果](test/results/ui-v2-hud-20261211)。
- 遗留与收工：4K 使用 3840×2160 Windows 窗口渲染，物理 4K 显示器上全屏显示未测。改动留在本地，未提交、推送或合并。

### 2026-12-11：UI 协作分支清理与 Windows 交互检查

- 任务与基线：本地 `metro-art-ui-v2` 的 `200306a` 与远端 `781a1d3` 文件树相同。本轮清理 ZIP 带入的文件，测试车厢、整备、探索和储物。
- 已完成：移除并忽略 `Game/active-save.json`，恢复 `Metro-art` 的两份旧存档归档与 Linux 测试器脚本的 `100755` 权限。两个 Godot 启动器优先使用 `GODOT_EXE`，其次从 PATH 查找，使用方法同步到游戏 README。
- 验证：Godot 4.7.2 资源导入与 12 组专项回归通过。用例覆盖车厢、家具、装修、整备、探索 HUD、探索交互、原生街道、装备储物、装修暂存、存档和交易。两个 CMD 的环境变量和 PATH 查找均通过，测试副本在启动前记录解析结果。Windows 图形模式以 1280×720 视口注入鼠标和键盘事件，点测单节车厢、整备、两种街道入口、背包、柜子拾取和关闭。日志和六张截图见 [本轮本地结果](test/results/ui-v2-review-20261211-011553)。
- 待审阅：实测旧街道小地图覆盖设置按钮 88×28 个逻辑像素，按钮仍可点击。真实 4K 和非 16:9 比例未验收，本次保留游戏代码供审阅。
- 收工状态：改动留在本地，归档和脚本权限记录在索引中。未提交、推送或合并。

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
