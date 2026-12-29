extends "res://scripts/state.gd"

var base_name: String = "未命名基地"

const Recovery = preload("res://scripts/core/medicine_recovery.gd")
const Refresh = preload("res://scripts/exploration/loot_refresh.gd")
var trip_sources := {}
var trip_permits := {}
var checkpoint_notice := ""

const Markets = preload("res://scripts/cabin_markets.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const AutoRepair = preload("res://scripts/auto_repair.gd")
const SaveSummary = preload("res://scripts/core/save_summary.gd")
const START_STATION := "四平路"
const SMALL := Vector2i(5, 4)
const LARGE := Vector2i(6, 5)
const LOCKER := Vector2i(12, 7)
const FOOTPRINTS := {
	"computer": Vector2i(2, 2), "copper": Vector2i(1, 2), "tools": Vector2i(3, 1),
	"book": Vector2i(1, 2), "meds": Vector2i(2, 2),
	"circuit": Vector2i(2, 1), "powercore": Vector2i(3, 2),
	"relic": Vector2i(2, 2),
	"aaa": Vector2i.ONE, "water": Vector2i.ONE, "ration": Vector2i.ONE,
	"tire": Vector2i(2, 2), "bolts": Vector2i.ONE, "steel_plate": Vector2i(3, 1),
	"car_battery": Vector2i(2, 2), "engine": Vector2i(3, 2),
}
const SUPPLY_NAMES := {"aaa": "七号电池", "water": "饮用水", "ration": "口粮"}
const RARITY := {
	"computer": 0,
	"book": 0, "copper": 0, "tools": 1,
	"meds": 2, "circuit": 2, "relic": 2, "powercore": 3,
	"aaa": 0, "water": 0, "ration": 0,
	"tire": 0, "bolts": 0, "steel_plate": 1, "car_battery": 2, "engine": 3,
}
const RARITY_NAMES := ["普通", "少见", "稀有", "珍稀"]
const RARITY_COLORS := [Color("60cf98"), Color("f3ce57"), Color("ff914c"), Color("fa5864")]
const EPOCH := "2026-07-11T00:00:00"
const CABIN_SAVE_VERSION := 24
const ItemCatalog = preload("res://scripts/items/item_catalog.gd")
static var ITEM_DEFINITIONS: Dictionary = {}
const MAX_CARRIAGES := 3
const EXPANSION_COST := {"steel_plate": 2, "bolts": 4, "tools": 1}
const EXTRA_TRAVEL_COST := 10
const EXTRA_DAILY_COST := 2.0

const CAR_CAPACITY := 500.0
const CAR_START_POWER := 100.0
const HEAVY_DEPOSIT := 200
const ACCOUNT_START_POWER := 20.0
const DEBT_DAY_LIMIT := 3
const DEBT_END_REASON := "连续三天欠费未结清"
const STATION_CHARGE_CAP := 200
const TRAVEL_COST_PER_STOP := 30
const BATTERY_FILL_COST := 2.0
const COMPUTER_DAILY_COST := 2.0
const FULL_CHARGE := 100
const FLASHLIGHT_DRAIN_PER_SECOND := 5.0
const NO_CELL := -1
const BATTERY_CONTAINERS := ["bag", "locker", "pocket", "preparation"]
const TRIP_LIMIT_SECONDS := 90
const BLACKOUT_INTERVAL := 5
const EMERGENCY_RATE := 2.0
const REPAIR_BULLETIN := "十号线、八号线与十八号线，部分路段积水堵塞，正在抢修中。"
const MAIL_BULLETIN := "民生简讯｜本市与东北地区部分安置区恢复民用邮件往来，首批开放地区名单详见各站通信所公告。"
const MAIL_DAYS := 3
# 每天抽取一项。播报和实际交易共用同一涨跌幅。
const MARKET_EVENTS := [
	{"kind": "copper", "percent": 10, "cause": "排水泵站加紧抢修"},
	{"kind": "meds", "percent": 10, "cause": "江浦路医疗站增补储备"},
	{"kind": "circuit", "percent": 10, "cause": "南线通信设备集中检修"},
	{"kind": "steel_plate", "percent": -10, "cause": "国权路站回收了一批废旧车厢"},
	{"kind": "book", "percent": -10, "cause": "复旦大学站开放旧书库"},
	{"kind": "tire", "percent": 10, "cause": "地面运输队集中换胎"},
]

var carriage_count := 1
var station := START_STATION
const PREPARATION := Vector2i(8, 6)
const EQUIPMENT_ROW := Vector2i(6, 1)
const TOOL_CAPABILITIES := {"flashlight":"light", "crowbar":"crowbar", "wrench":"wrench", "large_backpack":"wide"}
var preparation: Array[Dictionary] = []
var storage_sizes: Dictionary = {}
var technologies: Dictionary = {}
var locker: Array[Dictionary] = []
var wide_bag := false
var collected: Dictionary = {}
# Keep authored totals separate from permanent, per-vehicle removal counts.
var vehicle_totals := {}
var vehicle_removed := {}
var gear: Dictionary = {}
var next_id := 1
var active_item: Dictionary = {}
var backpack_item: Dictionary = {}
var pocket: Array[Dictionary] = []
const Storage=preload("res://scripts/storage/storage_component.gd")
const Equipment=preload("res://scripts/items/equipment_rules.gd")
var market_usage: Dictionary = {}
var content_flags: Dictionary = {}
# Older saves without campaign progress stay in free play.
var story: Dictionary = {}
signal story_event(kind: String)
signal surface_pickup(slot: int, kind: String)
signal quest_progress_changed
var story_clock_ms := -1

func mark_story(key: String, enabled := true) -> void:
	if has_story(key) == enabled: return
	if enabled:
		content_flags["plot/" + key] = true
		Refresh.on_story_flag(self, key)
	else: content_flags.erase("plot/" + key)
	quest_progress_changed.emit()

func has_story(key: String) -> bool:
	return content_flags.get("plot/" + key, false)

func story_pause(frozen: bool) -> void:
	var now := Time.get_ticks_msec()
	if frozen and trip_active and sheltered_ms < 0 and story_clock_ms < 0:
		story_clock_ms = now
	elif not frozen and story_clock_ms >= 0:
		if trip_active: trip_deadline_ms += now - story_clock_ms
		story_clock_ms = -1
# Charge belongs to the lamp. Storing it or equipping another one must not transfer the cell.
var installed_charge: int:
	get:
		return int(equipped_flashlight().get("cell_charge", NO_CELL))
	set(value):
		var lamp := equipped_flashlight()
		if not lamp.is_empty():
			lamp.cell_charge = value
var flashlight_on := false
var flashlight_drain := 0.0
var trip_deadline_ms := 0
var sheltered_ms := -1
var trip_loot_keys: Array[String] = []
var debt := 0.0
var days_in_debt := 0
var days_without_water := 0
var days_without_food := 0
var drank_today := false
var ate_today := false
var game_over_reason := ""
var car_power := CAR_START_POWER
var world_seed := randi()
var charger_used: Dictionary = {}
var trip_loot: Array[String] = []
# Player drops retain the actual inventory entry for this trip only.
var trip_drops: Dictionary = {}
var trip_loot_station := ""
var auto_repair_level := 0

func _init() -> void:
	ITEM_DEFINITIONS = ItemCatalog.resources()
	backpack_item={"id":0,"kind":"small_backpack","x":0,"y":0,"rotated":false,"mirrored":false}
	account = ACCOUNT_START_POWER
	give_starter_supplies()
	give_preparation_tools(true)
	backpack_item.id=next_id;next_id+=1

func date_unix(extra_days: int = 0) -> int:
	return Time.get_unix_time_from_datetime_string(EPOCH) + (day - 1 + extra_days) * 86400

func date_text(extra_days: int = 0) -> String:
	return Time.get_date_string_from_unix_time(date_unix(extra_days)).replace("-", ".")

func weather() -> String:
	return ["阴", "小雨", "雾", "晴"][(day - 1) % 4]

func market_event() -> Dictionary:
	return MARKET_EVENTS[station_roll("", "daily_market", MARKET_EVENTS.size() - 1)]

func market_multiplier(kind: String) -> float:
	var event := market_event()
	return 1.0 + float(event.percent) / 100.0 if event.kind == kind else 1.0

func news_charger() -> String:
	# 只播报当前试玩区能到达的常规充电站。
	var stations := Markets.CHARGERS.filter(func(place): return Markets.STATION_OVERRIDES.has(place))
	if stations.is_empty(): stations = Markets.CHARGERS
	return stations[station_roll("", "daily_charger", stations.size() - 1)]

func power_news() -> String:
	if is_blackout():
		return "今日全线停电，充电站暂停，满电七号电池涨价 50%。"
	if is_blackout(1):
		return "明日计划停电，可提前充满备用电池。"
	var location := news_charger()
	var station_name := location if location.ends_with("站") else location + "站"
	var supply := daily_charger_supply(location)
	if supply == 0:
		return "%s今日无可用充电配额。" % station_name
	var status := "供电平稳"
	if supply < TRAVEL_COST_PER_STOP * 2:
		status = "供电紧张"
	elif supply >= STATION_CHARGE_CAP * 0.75:
		status = "供电充足"
	return "%s%s，今日充电配额 %d 度。" % [station_name, status, supply]

func news() -> String:
	var event := market_event()
	var change := "上涨" if event.percent > 0 else "下跌"
	var quote := "%s，%s报价%s%d%%。" % [event.cause, item_name(event.kind), change, absi(event.percent)]
	var lines := PackedStringArray([quote, power_news(), REPAIR_BULLETIN])
	if day <= MAIL_DAYS:
		lines.append(MAIL_BULLETIN)
	return "\n".join(lines)

func is_blackout(extra_days: int = 0) -> bool:
	return (day + extra_days) % BLACKOUT_INTERVAL == 0

func tutorial_charge(location: String) -> bool:
	return location == "同济大学" and has_story("returned") and not has_story("independent") and not has_story("charged")

func has_charger(location: String) -> bool:
	if tutorial_charge(location): return true
	return location in Markets.CHARGERS and Rail.station_open(location)

func station_roll(location: String, purpose: String, maximum: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, location, purpose])
	return rng.randi_range(0, maximum)

func daily_charger_supply(location: String) -> int:
	return station_roll(location, "charger", roundi(STATION_CHARGE_CAP / 10.0)) * 10

func charger_stock(location: String) -> float:
	if tutorial_charge(location): return STATION_CHARGE_CAP
	if is_blackout() or not has_charger(location):
		return 0.0
	return maxf(0.0, daily_charger_supply(location) - float(charger_used.get(location, 0.0)))

func car_charge_limit() -> float:
	return minf(charger_stock(station), CAR_CAPACITY - car_power)

func charge_car(requested: float) -> float:
	if trip_active or not game_over_reason.is_empty() or not is_finite(requested) or requested <= 0.0:
		return 0.0
	var amount := car_charge_limit()
	if amount <= 0.0:
		return 0.0
	amount = minf(requested, amount)
	spend_or_owe(amount)
	car_power += amount
	if tutorial_charge(station): mark_story("charged")
	charger_used[station] = float(charger_used.get(station, 0.0)) + amount
	return amount

# 电贩子按实际补入的车电收费，不占充电站配额。
func emergency_quote(requested: float) -> Dictionary:
	if trip_active or not game_over_reason.is_empty() or not is_finite(requested) or requested <= 0:
		return {}
	var amount := minf(snappedf(requested, 0.1), CAR_CAPACITY - car_power)
	if amount < 0.05: return {}
	var cost := snappedf(amount * EMERGENCY_RATE, 0.1)
	return {"amount": amount, "cost": cost, "debt": credit_shortfall(cost)}

func route_shortfall(destination: String) -> float:
	if not tutorial_allows_travel(destination): return 0.0
	var cost := extraction_cost(destination)
	if cost <= 0 or cost > CAR_CAPACITY: return 0.0
	return maxf(0.0, cost - car_power)

func buy_emergency_power(requested: float) -> float:
	var quote := emergency_quote(requested)
	if quote.is_empty(): return 0.0
	spend_or_owe(quote.cost)
	car_power = minf(CAR_CAPACITY, car_power + quote.amount)
	return quote.amount

func tutorial_allows_travel(destination: String) -> bool:
	if not story.get("enabled", false) or has_story("independent"):
		return true
	return story.get("node", "") == "B10" and destination == AutoRepair.STATION and station != destination

func travel_to(destination: String, steps: int) -> bool:
	if not Rail.station_open(destination) or not tutorial_allows_travel(destination):
		return false
	var cost := steps * travel_cost_per_stop()
	if trip_active or not game_over_reason.is_empty() or destination == station or cost <= 0 or car_power < cost:
		return false
	car_power -= cost
	station = destination
	return true

func extraction_cost(destination: String) -> int:
	var route := Rail.route(station, destination)
	return -1 if route.is_empty() else (route.size() - 1) * travel_cost_per_stop()

func extract_at(destination: String) -> String:
	if not trip_active or remaining_ms() == 0:
		return "外出时间已用完。"
	if story.get("enabled", false) and destination != station and not has_story("pickup_unlocked"):
		return "异站接应尚未开通，请从原站撤离。"
	var cost := extraction_cost(destination)
	if cost < 0:
		return "车厢无法抵达这个站点。"
	if car_power < cost:
		return "车电不足。接应需要 %d 度，当前有 %s 度。" % [cost, str(snappedf(car_power, 0.1))]
	car_power -= cost
	station = destination
	_finish_return(true)
	return ""

func item_name(kind: String) -> String:
	if ITEM_DEFINITIONS.has(kind):
		return ITEM_DEFINITIONS[kind].display_name
	if SUPPLY_NAMES.has(kind):
		return SUPPLY_NAMES[kind]
	if AutoRepair.PART_NAMES.has(kind):
		return AutoRepair.PART_NAMES[kind]
	return ITEMS[kind].name

func reload_item_sheet() -> bool:
	if not ItemCatalog.update_from_sheet(): return false
	ITEM_DEFINITIONS = ItemCatalog.resources(false)
	return true

func item_hint(kind: String) -> String:
	var detail: String = ItemCatalog.definition(kind).get("description", "")
	return item_name(kind) + "  ·  " + rarity_name(kind) + ("\n" + detail if not detail.is_empty() else "")

func rarity_name(kind: String) -> String:
	return RARITY_NAMES[int(ItemCatalog.definition(kind).get("rarity",RARITY.get(kind,0)))]

func rarity_color(kind: String) -> Color:
	return RARITY_COLORS[int(ItemCatalog.definition(kind).get("rarity",RARITY.get(kind,0)))]

func bag_size() -> Vector2i:
	return Equipment.capacity(backpack_item,ITEM_DEFINITIONS)

func entries(container: String) -> Array[Dictionary]:
	if container=="pocket":return pocket
	if container=="backpack":
		var equipped: Array[Dictionary]=[]
		if not backpack_item.is_empty():equipped.append(backpack_item)
		return equipped
	if container == "active":
		var equipped: Array[Dictionary] = []
		if not active_item.is_empty(): equipped.append(active_item)
		return equipped
	if container == "battery":
		var slot: Array[Dictionary] = []
		if installed_charge != NO_CELL:
			slot.append({"id": NO_CELL, "kind": "aaa", "x": 0, "y": 0, "rotated": false, "charge": installed_charge})
		return slot
	if container == "preparation": return preparation
	return locker if container == "locker" else inventory

func grid_size(container: String) -> Vector2i:
	if container == "pocket": return EQUIPMENT_ROW
	if container == "active": return Vector2i(2, 2)
	if container=="backpack":return Vector2i(3,4)
	if container == "battery":
		return Vector2i.ONE
	if storage_sizes.has(container):return Vector2i(int(storage_sizes[container][0]),int(storage_sizes[container][1]))
	if container == "preparation": return PREPARATION
	return LOCKER if container == "locker" else bag_size()

func footprint(kind: String, rotated: bool = false) -> Vector2i:
	if ITEM_DEFINITIONS.has(kind):
		return ITEM_DEFINITIONS[kind].footprint(rotated)
	var shape: Vector2i = FOOTPRINTS[kind]
	return Vector2i(shape.y, shape.x) if rotated else shape

func item_cells(entry: Dictionary) -> Array[Vector2i]:
	return Storage.cells(ITEM_DEFINITIONS,entry)

func fits_item(cargo: Array[Dictionary], bounds: Vector2i, kind: String, cell: Vector2i, rotated: bool=false, mirrored: bool=false, ignore_id: int=-1) -> bool:
	var candidate := {"kind":kind,"x":cell.x,"y":cell.y,"rotated":rotated,"mirrored":mirrored}
	return fits(cargo,bounds,Rect2i(cell,footprint(kind,rotated)),ignore_id,item_cells(candidate))

func item_rect(entry: Dictionary) -> Rect2i:
	return Rect2i(Vector2i(entry.x, entry.y), footprint(entry.kind, entry.rotated))

func entry_at(container: String, cell: Vector2i) -> Dictionary:
	for entry in entries(container):
		if cell in item_cells(entry):
			return entry
	return {}

func find_entry(container: String, id: int) -> Dictionary:
	for entry in entries(container):
		if entry.id == id:
			return entry
	return {}

func item_within_bounds(entry: Dictionary,bounds: Vector2i) -> bool:
	for cell in item_cells(entry):
		if not Rect2i(Vector2i.ZERO,bounds).has_point(cell):return false
	return true

func fits(cargo: Array[Dictionary], bounds: Vector2i, box: Rect2i, ignore_id: int = -1, mask: Array[Vector2i] = []) -> bool:
	return Storage.fits(ITEM_DEFINITIONS,cargo,bounds,box,ignore_id,mask)

func can_drop_on_ground(selection: Dictionary) -> bool:
	if not trip_active or remaining_ms() <= 0 or selection.get("source", "") not in ["bag", "pocket"]:
		return false
	return not find_entry(selection.source, selection.get("id", -1)).is_empty()

func drop_on_ground(selection: Dictionary, slot: int) -> bool:
	if not can_drop_on_ground(selection) or slot < 0 or slot > trip_loot.size():
		return false
	if slot == trip_loot.size():
		trip_loot.append("")
		trip_loot_keys.append("")
	elif slot >= trip_loot_keys.size() or trip_loot_keys[slot] != "" or trip_drops.has(slot):
		return false
	var item := find_entry(selection.source, selection.id)
	entries(selection.source).erase(item)
	trip_drops[slot] = item
	sync_carried_tools()
	return true

func ground_kind(slot: int) -> String:
	if slot < 0 or slot >= trip_loot.size() or not trip_active:
		return ""
	if trip_drops.has(slot): return trip_drops[slot].kind
	var key := collection_key(slot)
	if collection_slot(slot) in collected.get(key, []): return ""
	var kind := trip_loot[slot]
	if kind.is_empty(): return ""
	if trip_sources.has(key):
		if not Refresh.visible(self, key, kind): return ""
	elif ItemCatalog.reserved(kind): return ""
	return kind

func collection_key(slot: int) -> String:
	return trip_loot_keys[slot] if slot >= 0 and slot < trip_loot_keys.size() else trip_loot_station

func collection_slot(slot: int) -> int:
	return 0 if slot >= 0 and slot < trip_loot_keys.size() else slot

func roll_loot(danger: int, crowbar: bool, location: String = "") -> Array[String]:
	if location.is_empty():
		location = station
	var rare_chance := 12 + 6 * danger
	var medical := station_roll(location, "medical", 99) < rare_chance
	var circuit := station_roll(location, "circuit", 99) < rare_chance
	var powercore := danger >= 3 and crowbar and station_roll(location, "powercore", 99) < 12
	return ["copper", "tools", "meds" if medical else "book", "powercore" if powercore else "", "circuit" if circuit else ""]

func picked(container: String, id: int) -> Dictionary:
	if container == "ground":
		var kind := ground_kind(id)
		if trip_drops.has(id): return trip_drops[id]
		return {} if kind.is_empty() else {"kind": kind, "rotated": false}
	return find_entry(container, id)

func equipped_flashlight() -> Dictionary:
	for item in pocket:
		if item.kind == "flashlight": return item
	return {}

# Use the same orientation for drop previews, validation and placement in the single-row strip.
func drop_pose(selection: Dictionary, target: String, cell: Vector2i) -> Dictionary:
	var kind: String = picked(selection.source, selection.id).get("kind", "")
	if kind.is_empty(): return {}
	var rotated: bool = selection.get("rotated", false)
	if target == "pocket" and kind == "flashlight":
		rotated = false
	elif target == "pocket" and kind == "wrench":
		rotated = true
		if cell.x >= Equipment.WRENCH_X and cell.x < Equipment.SPARE_X: cell.x = Equipment.WRENCH_X
	elif target == "pocket" and EQUIPMENT_ROW.x > cell.x and cell.x >= 0:
		var shape := footprint(kind, rotated)
		if shape.y > 1 and shape.x == 1:
			rotated = not rotated
			shape = footprint(kind, rotated)
		cell.x = mini(cell.x, EQUIPMENT_ROW.x - shape.x)
	return {"kind":kind, "x":cell.x, "y":cell.y, "rotated":rotated, "mirrored":selection.get("mirrored",false)}

func _empty_lamp_for_drop(entry: Dictionary, source: String, target: String, cell: Vector2i) -> Dictionary:
	if entry.kind != "aaa" or source not in BATTERY_CONTAINERS or target not in BATTERY_CONTAINERS:
		return {}
	var lamp := entry_at(target, cell)
	# A drained battery still occupies the lamp and must survive a direct drop.
	if lamp.get("kind") == "flashlight" and lamp.get("cell_charge", NO_CELL) == NO_CELL:
		return lamp
	return {}

func can_place(selection: Dictionary, target: String, cell: Vector2i) -> bool:
	if not valid_container(target) or not valid_container(selection.get("source",""),true) or trip_active and (is_base_container(target) or is_base_container(selection.source)):
		return false
	var source: String = selection.source
	if source == "ground" and remaining_ms() == 0:
		return false
	var id: int = selection.id
	var entry := picked(source, id)
	if entry.is_empty():
		return false
	if target in ["active","backpack"]:return not Equipment.plan(self,selection,target,cell).has("error")
	if source=="backpack" and not inventory.is_empty():return false
	if source=="backpack" and target=="bag":return false
	if target == "battery":
		return not equipped_flashlight().is_empty() and source in BATTERY_CONTAINERS and entry.kind == "aaa" and cell == Vector2i.ZERO
	if source == "battery" and target not in BATTERY_CONTAINERS:
		return false
	if not _empty_lamp_for_drop(entry, source, target, cell).is_empty():
		return true
	var pose := drop_pose(selection, target, cell)
	if target == "pocket" and not Equipment.pocket_slot(entry.kind, Vector2i(pose.x,pose.y), pose.rotated):
		return false
	return fits_item(entries(target),grid_size(target),entry.kind,Vector2i(pose.x,pose.y),pose.rotated,pose.mirrored,id if source==target else -1)

func place(selection: Dictionary, target: String, cell: Vector2i) -> bool:
	if not can_place(selection, target, cell):
		return false
	var source: String = selection.source
	if target in ["active","backpack"]:return Equipment.apply(self,selection,target,cell)
	var id: int = selection.id
	var entry := picked(source, id)
	var target_lamp := _empty_lamp_for_drop(entry, source, target, cell)
	if target == "battery" or (target == "pocket" and not target_lamp.is_empty()):
		install_battery(entry, source)
		return true
	if not target_lamp.is_empty():
		target_lamp.cell_charge = entry.charge
		if entry.has("loot_source"):
			target_lamp.cell_source = entry.loot_source
		entries(source).erase(entry)
		return true
	if source == "battery":
		var spare := make_entry("aaa", cell, selection.rotated)
		spare.mirrored=selection.get("mirrored",false)
		spare.charge = installed_charge
		var lamp := equipped_flashlight()
		if lamp.has("cell_source"):
			spare.loot_source = lamp.cell_source
			lamp.erase("cell_source")
		entries(target).append(spare)
		installed_charge = NO_CELL
		flashlight_on = false
		flashlight_drain = 0.0
		return true
	var pose := drop_pose(selection, target, cell)
	var fresh_pickup := source == "ground" and not trip_drops.has(id)
	if source == "ground" and trip_drops.has(id):
		# Picking our own item back up must not mint a new item or replay a story trigger.
		trip_drops.erase(id)
	elif source == "ground":
		var key := collection_key(id)
		if not collected.has(key):
			collected[key] = []
		collected[key].append(collection_slot(id))
		entry = make_entry(entry.kind, cell, selection.rotated)
	elif source != target:
		if source == "active": active_item = {}
		elif source=="backpack":backpack_item={}
		else: entries(source).erase(entry)
	if source != target:
		entries(target).append(entry)
	entry.x = pose.x
	entry.y = pose.y
	entry.rotated = pose.rotated
	entry.mirrored = selection.get("mirrored",entry.get("mirrored",false))
	if source in ["backpack","pocket","active","bag","preparation"] or target in ["backpack","pocket","active","bag","preparation"]: sync_carried_tools()
	elif trip_active and gear.get("inventory_tools",false): sync_carried_tools()
	if fresh_pickup:
		Refresh.picked(self, collection_key(id), entry)
		surface_pickup.emit(id, entry.kind)
		story_event.emit("pickup/" + str(entry.kind))
	return true

func make_entry(kind: String, cell: Vector2i, rotated: bool) -> Dictionary:
	kind = ItemCatalog.runtime_id(kind)
	var entry := {"id": next_id, "kind": kind, "x": cell.x, "y": cell.y, "rotated": rotated,"mirrored":false}
	if kind == "aaa":
		entry.charge = FULL_CHARGE
	next_id += 1
	return entry

func used_cells(container: String) -> int:
	var occupied := 0
	for entry in entries(container):
		occupied += item_cells(entry).size()
	return occupied

func enroll_auto_repair(level: int) -> String:
	if station != AutoRepair.STATION or trip_active or not game_over_reason.is_empty():
		return "请到同济大学站的培训点报名。"
	if level < 1 or level > AutoRepair.COURSES.size() or level != auto_repair_level + 1:
		return "请按顺序报名尚未学过的课程。"
	var fee: int = AutoRepair.COURSES[level - 1].fee
	if account < fee:
		return "报名需要 %d 度账户余额。" % fee
	account -= fee
	auto_repair_level = level
	quest_progress_changed.emit()
	return ""

func has_wrench() -> bool:
	return cargo_has_tool(pocket, "wrench") or cargo_has_tool(inventory, "wrench")

func equip_wrench() -> String:
	if cargo_has_tool(pocket, "wrench"): return ""
	for item in inventory:
		if item.kind == "wrench": return auto_place({"source":"bag", "id":item.id}, "pocket")
	return "未携带扳手。"

func vehicle_capacity(vehicle_id: String, kind: String) -> int:
	return maxi(0, int(vehicle_totals.get(vehicle_id, AutoRepair.DEFAULT_PARTS).get(kind, 0)))

func vehicle_remaining(vehicle_id: String, kind: String) -> int:
	var taken := int(vehicle_removed.get(vehicle_id, {}).get(kind, 0))
	return maxi(0, vehicle_capacity(vehicle_id, kind) - taken)

func vehicle_part_taken(vehicle_id: String, kind: String) -> bool:
	return vehicle_remaining(vehicle_id, kind) == 0

func salvage_vehicle_part(vehicle_id: String, kind: String) -> String:
	if not trip_active or remaining_ms() == 0:
		return "外出时间已用完。"
	if not has_wrench():
		return "需要随身携带扳手。"
	var level := AutoRepair.required_level(kind)
	if level == 0 or auto_repair_level < level:
		return "尚未掌握这项拆解。"
	if vehicle_id.is_empty() or vehicle_part_taken(vehicle_id, kind):
		return "这辆车的该零件已经拆完。"
	if not add_supply(kind, "bag"):
		return "背包没有合适的空位。"
	var taken: Dictionary = vehicle_removed.get(vehicle_id, {})
	taken[kind] = int(taken.get(kind, 0)) + 1
	vehicle_removed[vehicle_id] = taken
	return ""

func market_offer(side: String, kind: String, location: String = "", charge: int = FULL_CHARGE) -> Dictionary:
	if ItemCatalog.reserved(kind): return {}
	var market_station := station if location.is_empty() else location
	var terms: Array = Markets.stock_terms(market_station, kind) if side == "stock" else Markets.demand(market_station).get(kind, [])
	if terms.is_empty():
		return {}
	var used: int = market_usage.get(market_key(market_station, side, kind), 0)
	# 旧电芯按新电芯的表价和行情折算，收购额度仍单独计数。
	var price_kind := "suit_cell" if kind == "old_suit_cell" else kind
	var multiplier := 1.5 if kind == "aaa" and is_blackout() else market_multiplier(price_kind)
	var data := ItemCatalog.definition(price_kind)
	var reference := float(data.get("reference_price", 0))
	if reference > 0: multiplier *= float(data.price) / reference
	if side == "demand" and kind == "aaa":
		multiplier *= lerpf(0.5, 1.0, float(charge) / FULL_CHARGE)
	return {
		"price": snappedf(float(terms[0]) * multiplier, 0.1),
		"remaining": maxi(0, int(terms[1]) - used),
	}

func market_key(location: String, side: String, kind: String) -> String:
	return "%s/%s/%s" % [location, side, kind]

func record_trade(side: String, kind: String) -> void:
	if side == "demand" and ItemCatalog.definition(kind).get("category") == "materials":
		mark_story("sold")
		if station == "同济大学" and has_story("returned"): mark_story("lesson_sale")
	var key := market_key(station, side, kind)
	market_usage[key] = market_usage.get(key, 0) + 1

func credit_shortfall(amount: float) -> float:
	return snappedf(maxf(0.0, amount - account), 0.1)

func spend_or_owe(amount: float) -> void:
	debt = snappedf(debt + credit_shortfall(amount), 0.1)
	account = maxf(0.0, account - amount)

func sell(id: int) -> float:
	var entry := find_entry("bag", id)
	if trip_active or entry.is_empty() or not game_over_reason.is_empty():
		return 0.0
	var offer := market_offer("demand", entry.kind, station, int(entry.get("charge", FULL_CHARGE)))
	if offer.is_empty() or offer.remaining == 0:
		return 0.0
	var paid: float = offer.price
	inventory.erase(entry)
	var repayment := minf(paid, debt)
	debt = snappedf(debt - repayment, 0.1)
	account += paid - repayment
	record_trade("demand", entry.kind)
	return paid

func purchase(kind: String) -> String:
	if trip_active or not game_over_reason.is_empty():
		return "回到车厢后可交易。"
	var offer := market_offer("stock", kind)
	if offer.is_empty():
		return "本站不出售这件物品。"
	if offer.remaining == 0:
		return "今天的库存已售完。"
	var cost: float = offer.price
	if not add_supply(kind, "bag"):
		return "背包没有合适的空位。"
	spend_or_owe(cost)
	record_trade("stock", kind)
	return ""

func trade_item(id: int, container: String = "locker") -> Dictionary:
	var entry := find_entry(container, id)
	return find_entry("bag", id) if container == "locker" and entry.is_empty() else entry

func preview_container_trade(buy_kinds: Array, sell_ids: Array, container: String = "locker") -> Dictionary:
	var result := {
		"buy_total": 0.0,
		"sell_total": 0.0,
		"net_delta": 0.0,
		"shortfall": 0.0,
		"buy_items": [],
		"sell_items": [],
		"problem": "",
	}
	if trip_active or not game_over_reason.is_empty():
		result.problem = "回到车厢后可交易。"
		return result
	if buy_kinds.is_empty() and sell_ids.is_empty():
		result.problem = "请先将物品拖入交易盘。"
		return result

	var sell_counts := {}
	var seen_sell := {}
	var sell_total := 0.0
	for raw_id in sell_ids:
		var id := int(raw_id)
		if seen_sell.has(id):
			result.problem = "卖出盘存在重复物品。"
			return result
		seen_sell[id] = true
		var entry := trade_item(id, container)
		if entry.is_empty():
			result.problem = "找不到待出售的物品。"
			return result
		var offer := market_offer("demand", entry.kind, station, int(entry.get("charge", FULL_CHARGE)))
		if offer.is_empty():
			result.problem = "本站不收购%s。" % item_name(entry.kind)
			return result
		sell_counts[entry.kind] = int(sell_counts.get(entry.kind, 0)) + 1
		if int(sell_counts[entry.kind]) > int(offer.remaining):
			result.problem = "本站今日%s收购额度已满。" % item_name(entry.kind)
			return result
		sell_total += float(offer.price)
		result.sell_items.append({"source": "bag" if entry in inventory else container, "id": id, "kind": entry.kind, "price": float(offer.price)})

	var buy_counts := {}
	var buy_total := 0.0
	for raw_kind in buy_kinds:
		var kind := ItemCatalog.runtime_id(str(raw_kind))
		var offer := market_offer("stock", kind)
		if offer.is_empty():
			result.problem = "本站不出售%s。" % item_name(kind)
			return result
		buy_counts[kind] = int(buy_counts.get(kind, 0)) + 1
		if int(buy_counts[kind]) > int(offer.remaining):
			result.problem = "%s今日库存不足。" % item_name(kind)
			return result
		buy_total += float(offer.price)
		result.buy_items.append({"kind": kind, "price": float(offer.price)})

	# Verify post-sale capacity in target container atomically.
	var simulated: Array[Dictionary] = []
	for entry in entries(container):
		if not seen_sell.has(int(entry.id)):
			simulated.append(entry.duplicate(true))
	var bounds := grid_size(container)
	for raw_kind in buy_kinds:
		var kind := ItemCatalog.runtime_id(str(raw_kind))
		var placement := Storage.first_free(ITEM_DEFINITIONS, simulated, bounds, kind, false)
		if placement.is_empty():
			result.problem = "储物柜空间不足，无法放入全部买入物品。"
			return result
		simulated.append({"id": -1 - simulated.size(), "kind": kind, "x": placement.cell.x, "y": placement.cell.y, "rotated": placement.rotated, "mirrored": false})

	buy_total = snappedf(buy_total, 0.1)
	sell_total = snappedf(sell_total, 0.1)
	var net_delta := snappedf(sell_total - buy_total, 0.1)
	var available_after_sell := account + maxf(0.0, sell_total - debt)
	result.buy_total = buy_total
	result.sell_total = sell_total
	result.net_delta = net_delta
	result.shortfall = snappedf(maxf(0.0, buy_total - available_after_sell), 0.1)
	return result

func commit_container_trade(buy_kinds: Array, sell_ids: Array, container: String = "locker") -> Dictionary:
	var quote := preview_container_trade(buy_kinds, sell_ids, container)
	if not quote.problem.is_empty():
		return quote
	var old_debt := debt
	for item in quote.sell_items:
		var entry := find_entry(item.source, int(item.id))
		if not entry.is_empty():
			entries(item.source).erase(entry)
			record_trade("demand", entry.kind)
	for item in quote.buy_items:
		add_supply(str(item.kind), container)
		record_trade("stock", str(item.kind))
	var sell_total := float(quote.sell_total)
	var repaid := minf(sell_total, debt)
	if sell_total > 0.0:
		debt = snappedf(debt - repaid, 0.1)
		account = snappedf(account + sell_total - repaid, 0.1)
	var buy_total := float(quote.buy_total)
	var added_debt := 0.0
	if buy_total > 0.0:
		var before_buy_debt := debt
		spend_or_owe(buy_total)
		added_debt = snappedf(debt - before_buy_debt, 0.1)
	quote.repaid = snappedf(repaid, 0.1)
	quote.added_debt = added_debt
	sync_carried_tools()
	quote.old_debt = old_debt
	return quote

func first_free_placement(kind: String, container: String, mirrored:bool=false) -> Dictionary:
	if container == "pocket": return Equipment.pocket_space(self,pocket,ItemCatalog.runtime_id(kind),mirrored)
	return Storage.first_free(ITEM_DEFINITIONS,entries(container),grid_size(container),ItemCatalog.runtime_id(kind),mirrored)

func add_supply(kind: String, container: String) -> bool:
	if ItemCatalog.reserved(kind): return false
	var placement := first_free_placement(kind, container)
	if placement.is_empty():
		return false
	entries(container).append(make_entry(kind, placement.cell, placement.rotated))
	return true

func pick_up_ground(slot: int) -> bool:
	var kind := ground_kind(slot)
	if kind.is_empty() or remaining_ms() == 0:
		return false
	var mirrored: bool = trip_drops.get(slot, {}).get("mirrored", false)
	for target in ["bag","pocket"]:
		var placement:=first_free_placement(kind,target,mirrored)
		if not placement.is_empty():return place({"source":"ground","id":slot,"rotated":placement.rotated,"mirrored":mirrored},target,placement.cell)
	if trip_active and backpack_item.get("kind") == "small_backpack" and not has_story("pack_hint_seen") and not has_story("done/PackFull"):
		story_event.emit("small_bag_full")
	return false

func give_starter_supplies() -> void:
	for kind in ["aaa", "water", "ration"]:
		if not add_supply(kind, "bag"):
			add_supply(kind, "locker")

func supply_count(kind: String) -> int:
	kind = ItemCatalog.runtime_id(kind)
	var count := 0
	for entry in inventory + pocket + all_base_cargo():
		if entry.kind == kind:
			count += 1
	return count

# Kept for older callers. Only trade and explicit story hand-ins remove food.
func consume_supply(_kind: String) -> String:
	return "已停用个人饮食。"

func usable_spares() -> int:
	var count := 0
	for entry in inventory:
		if entry.kind == "aaa" and entry.charge > 0:
			count += 1
	return count

func spare_battery() -> Dictionary:
	var best: Dictionary = {}
	var charge_to_beat := maxi(installed_charge, 0)
	for entry in inventory:
		if entry.kind == "aaa" and entry.charge > charge_to_beat:
			best = entry
			charge_to_beat = entry.charge
	return best

func replace_battery() -> String:
	if equipped_flashlight().is_empty(): return "请先装备手电筒。"
	var entry := spare_battery()
	if entry.is_empty():
		return "背包里没有电量更高的可用七号电池。"
	install_battery(entry)
	return ""

func install_battery(entry: Dictionary, source: String = "bag") -> void:
	if equipped_flashlight().is_empty() or entry.get("kind") != "aaa" or entry not in entries(source): return
	var replacement: int = entry.charge
	var lamp := equipped_flashlight()
	var old_source: String = lamp.get("cell_source", "")
	lamp.erase("cell_source")
	if entry.has("loot_source"):
		lamp.cell_source = entry.loot_source
		entry.erase("loot_source")
	if not old_source.is_empty(): entry.loot_source = old_source
	if installed_charge == NO_CELL:
		entries(source).erase(entry)
	else:
		entry.charge = installed_charge
	installed_charge = replacement
	flashlight_drain = 0.0
	if installed_charge <= 0: flashlight_on = false

func toggle_flashlight() -> String:
	if not trip_active or remaining_ms() == 0:
		return "外出时间已用完。"
	if equipped_flashlight().is_empty(): return "请先将手电筒放入装备栏。"
	if installed_charge <= 0:
		return "手电筒没有电，请装入有电的七号电池。"
	flashlight_on = not flashlight_on
	return ""

func tick_flashlight(delta: float) -> void:
	if not trip_active or not flashlight_on:
		return
	if installed_charge <= 0:
		flashlight_on = false
		return
	flashlight_drain += delta * FLASHLIGHT_DRAIN_PER_SECOND
	var spent := mini(floori(flashlight_drain + 0.000001), installed_charge)
	flashlight_drain = maxf(0.0, flashlight_drain - spent)
	installed_charge -= spent
	if installed_charge == 0:
		flashlight_on = false
		flashlight_drain = 0.0

func battery_fill_cost(charge_level: int) -> float:
	if charge_level == NO_CELL:
		return 0.0
	return ceilf((FULL_CHARGE - charge_level) * BATTERY_FILL_COST / FULL_CHARGE)

func rechargeable_cells() -> Array[Dictionary]:
	var cells: Array[Dictionary] = []
	if installed_charge != NO_CELL:
		cells.append({"title": "手电筒电池", "id": NO_CELL, "charge": installed_charge})
	for source in ["bag", "locker", "pocket"]:
		var number := 0
		for entry in entries(source):
			var lamp: bool = entry.kind == "flashlight"
			if lamp and (source == "pocket" or entry.get("cell_charge", NO_CELL) == NO_CELL): continue
			if not lamp and entry.kind != "aaa": continue
			number += 1
			var location: String = {"bag":"背包", "locker":"储物柜", "pocket":"装备"}[source]
			var title := "%s · %s %d" % [location, "手电筒" if lamp else "七号电池", number]
			cells.append({"title":title, "id":entry.id, "charge":entry.cell_charge if lamp else entry.charge, "source":source})
	return cells

func recharge_battery(id: int) -> String:
	if trip_active or not game_over_reason.is_empty():
		return "返回车厢后可给电池充电。"
	for cell in rechargeable_cells():
		if id != cell.id: continue
		var cost := battery_fill_cost(cell.charge)
		if cost <= 0.0: return "这节电池无需充电。"
		if car_power < cost: return "车内储电不足。"
		car_power -= cost
		if id == NO_CELL:
			installed_charge = FULL_CHARGE
			flashlight_drain = 0.0
		else:
			var entry := find_entry(cell.source, id)
			entry["charge" if entry.kind == "aaa" else "cell_charge"] = FULL_CHARGE
		return ""
	return "未找到电池。"

func next_day() -> void:
	Refresh.next_day(content_flags)
	super.next_day()
	collected.clear()
	market_usage.clear()
	charger_used.clear()
	car_power = overnight_power()

func overnight_power() -> float:
	return maxf(0.0, car_power - daily_power_cost())

func trip_limit() -> int:
	return TRIP_LIMIT_SECONDS

func remaining_ms() -> int:
	if not trip_active: return 0
	return sheltered_ms if sheltered_ms >= 0 else maxi(0, trip_deadline_ms - (story_clock_ms if story_clock_ms >= 0 else Time.get_ticks_msec()))

func enter_trip_shelter() -> void:
	if trip_active and sheltered_ms < 0:
		story_pause(false)
		sheltered_ms = remaining_ms()
		story_event.emit("shelter")

func leave_trip_shelter() -> void:
	if trip_active and sheltered_ms >= 0:
		trip_deadline_ms = Time.get_ticks_msec() + (sheltered_ms if story.get("enabled", false) else trip_limit() * 1000)
		sheltered_ms = -1

func suit_rent(heavy: bool) -> int:
	return 50 if heavy else 30

const HIGH_RADIATION_NOTICE := "高辐射区需要高级防护服。"

func radiation_blocked(location: String, heavy: bool) -> bool:
	return not heavy and Rail.STATIONS.has(location) and Rail.station_info(location).radiation >= 3

func depart(loadout: Dictionary, radiation: int, loot_station: String = "") -> String:
	if trip_active or not game_over_reason.is_empty():
		return "已经出发。"
	loadout = loadout.duplicate(true)
	if loadout.get("inventory_tools",false):
		loadout.merge(carried_tools(),true)
	else:
		loadout.light = not equipped_flashlight().is_empty()
	var heavy := bool(loadout.get("heavy", false))
	if (radiation >= 3 and not heavy) or radiation_blocked(station, heavy) or radiation_blocked(loot_station, heavy):
		return HIGH_RADIATION_NOTICE
	var packed:=Equipment.pack(self,inventory,bag_size())
	if packed.is_empty():return "已装备背包无法容纳这些物品，请先转移到仓库或口袋。"
	var deposit := HEAVY_DEPOSIT if loadout.get("heavy", false) else 0
	if account < deposit: return "高级防护服押金需要账户余额 %d 度。" % deposit
	inventory.assign(packed.entries)
	loadout.wide=bag_size()==LARGE
	account -= deposit
	loadout.deposit = deposit
	spend_or_owe(suit_rent(bool(loadout.get("heavy", false))))
	gear = loadout.duplicate()
	gear.wrench = has_wrench()
	gear.wrench_equipped = cargo_has_tool(pocket, "wrench")
	trip_loot_station = station if loot_station.is_empty() else loot_station
	var loot_radiation: int = radiation if loot_station.is_empty() else Rail.station_info(loot_station).radiation
	trip_loot = roll_loot(loot_radiation, gear.crowbar, trip_loot_station)
	if not loot_station.is_empty():
		trip_loot.append_array(["book", "copper", "tools", "book"])
	trip_loot.append("aaa")
	wide_bag = loadout.wide
	trip_active = true
	checkpoint_notice = ""
	Refresh.begin_trip(self)
	Recovery.begin_trip(self)
	sheltered_ms = -1
	trip_loot_keys.clear()
	trip_deadline_ms = Time.get_ticks_msec() + trip_limit() * 1000
	return ""

# Cleanup also runs on load. Only an actual extraction/rescue may settle cargo.
func _finish_return(return_suit: bool) -> void:
	Refresh.returned(self)
	checkpoint_notice = Recovery.settle(self)
	end_trip(return_suit)
	quest_progress_changed.emit()

func end_trip(return_suit := true) -> void:
	if trip_active and return_suit:
		account = snappedf(account + int(gear.get("deposit", 0)), 0.1)
	Refresh.clear_trip(self)
	trip_permits.clear()
	story_clock_ms = -1
	trip_active = false
	flashlight_on = false
	trip_deadline_ms = 0
	sheltered_ms = -1
	trip_loot_keys.clear()
	gear.clear()
	trip_loot.clear()
	trip_drops.clear()
	trip_loot_station = ""

func fail_trip() -> int:
	if not trip_active:
		return 0
	var deposit := int(gear.get("deposit", 0))
	inventory.clear()
	if not story.get("enabled", false): pocket.clear()
	backpack_item.clear()
	active_item.clear()
	installed_charge = NO_CELL
	flashlight_drain = 0.0
	_finish_return(false)
	return deposit

func survival_after_day() -> Dictionary:
	var overdue_days := days_in_debt + 1 if debt > 0.0 else 0
	# Keep the v20 save keys so the same slot can still be opened on older branches.
	return {
		"days_without_water": 0,
		"days_without_food": 0,
		"days_in_debt": overdue_days,
		"drank_today": false,
		"ate_today": false,
		"game_over_reason": DEBT_END_REASON if overdue_days >= DEBT_DAY_LIMIT else "",
	}

func save_next_day(path: String) -> Error:
	if trip_active or not game_over_reason.is_empty():
		return ERR_BUSY
	var data := save_data()
	data.day = day + 1
	data.daily_special = []
	Refresh.next_day(data.content_flags)
	data.charger_used = {}
	data.car_power = overnight_power()
	data.merge(survival_after_day(), true)
	var err := write_save(path, data)
	if err != OK:
		return err
	next_day()
	restore_vitals(data)
	return OK

func save_current(path: String) -> Error:
	if trip_active:
		return ERR_BUSY
	return write_save(path, save_data())

func save_data() -> Dictionary:
	return {
		"base_name": base_name, "version": CABIN_SAVE_VERSION, "day": day, "account": account, "station": station,
		"wide": bag_size()==LARGE, "bag": inventory, "locker": locker, "preparation": preparation, "storage_sizes": storage_capacity_snapshot(), "technologies":technologies.duplicate(), "active_item":active_item.duplicate(true), "backpack_item":backpack_item.duplicate(true), "pocket":pocket.duplicate(true),
		"installed_charge": installed_charge, "debt": debt,
		"days_in_debt": days_in_debt, "days_without_water": days_without_water,
		"days_without_food": days_without_food, "drank_today": drank_today,
		"ate_today": ate_today, "game_over_reason": game_over_reason,
		"car_power": car_power, "world_seed": world_seed, "charger_used": charger_used,
		"auto_repair_level": auto_repair_level,
		"story": story.duplicate(true),
		"vehicle_removed": vehicle_removed.duplicate(true),
		"daily_special": collected.keys().filter(func(id): return str(id).begins_with("street-special/")),
		"content_flags": content_flags.duplicate(true),
		"carriage_count": carriage_count,
	}

func write_save(path: String, data: Dictionary) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		return err
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	err = file.get_error()
	file.close()
	if err == OK:
		err = DirAccess.rename_absolute(temp, path)
	if err != OK:
		DirAccess.remove_absolute(temp)
	else:
		SaveSummary.write(path, data)
	return err

func restore_vitals(data: Dictionary) -> void:
	debt = float(data.get("debt", 0.0))
	days_in_debt = int(data.get("days_in_debt", 0))
	days_without_water = 0
	days_without_food = 0
	drank_today = false
	ate_today = false
	var reasons := PackedStringArray()
	for reason in str(data.get("game_over_reason", "")).split("、", false):
		if reason not in ["连续两天未喝水", "连续三天未进食"]:
			reasons.append(reason)
	game_over_reason = "、".join(reasons)

func valid_vitals(data: Dictionary) -> bool:
	var amount: Variant = data.get("debt")
	if not (amount is float or amount is int) or not is_finite(amount) or amount < 0:
		return false
	return (valid_index(data.get("installed_charge"), NO_CELL, FULL_CHARGE)
		and valid_index(data.get("days_in_debt"), 0, DEBT_DAY_LIMIT)
		and valid_index(data.get("days_without_water"), 0, 2)
		and valid_index(data.get("days_without_food"), 0, 3)
		and data.get("drank_today") is bool and data.get("ate_today") is bool
		and data.get("game_over_reason") is String)

func valid_car_state(data: Dictionary) -> bool:
	var power: Variant = data.get("car_power")
	var used: Variant = data.get("charger_used")
	if not (power is float or power is int) or not is_finite(power) or power < 0 or power > CAR_CAPACITY:
		return false
	if not valid_index(data.get("world_seed"), 0, 0xffffffff) or not used is Dictionary:
		return false
	for location in used:
		var amount: Variant = used[location]
		# 同济的教学配额用完后仍要能读回当日的用量记录。
		if (location != AutoRepair.STATION and location not in Markets.CHARGERS) or not (amount is float or amount is int):
			return false
		if not is_finite(amount) or amount < 0 or amount > STATION_CHARGE_CAP:
			return false
	return true

func load_cabin(path: String, known_stations: Array) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return false
	var data: Variant = parser.data
	if not data is Dictionary:
		return false
	return load_data(data,known_stations)

func load_data(data: Dictionary, known_stations: Array) -> bool:
	var version: Variant = data.get("version")
	if not valid_index(version, 1, CABIN_SAVE_VERSION):
		return false
	var progress = data.get("story", {})
	if not progress is Dictionary: return false
	for key in progress:
		if not progress[key] is String and not progress[key] is bool and not valid_index(progress[key], 0, 10000000): return false
	if version >= 3 and not valid_car_state(data):
		return false
	var removed: Variant = data.get("vehicle_removed", {})
	var daily: Variant = data.get("daily_special", [])
	if not removed is Dictionary or not daily is Array: return false
	for id in removed:
		if not id is String or id.is_empty() or not removed[id] is Dictionary: return false
		for part in removed[id]:
			if not AutoRepair.DEFAULT_PARTS.has(part) or not valid_index(removed[id][part], 0, 100000): return false
	for id in daily:
		if not id is String or not id.begins_with("street-special/"): return false
	if not valid_index(data.get("auto_repair_level", 0), 0, AutoRepair.COURSES.size()):
		return false
	if version >= 4 and not valid_index(data.get("carriage_count"), 1, MAX_CARRIAGES):
		return false
	var needs_upgrade: bool = version == 1
	if not needs_upgrade and not valid_vitals(data):
		return false
	if data.get("station") not in known_stations or not data.get("wide") is bool:
		return false
	var balance: Variant = data.get("account")
	if not (balance is float or balance is int) or not is_finite(balance) or balance < 0:
		return false
	if not valid_index(data.get("day"), 1, 100000):
		return false
	var raw_sizes: Variant=data.get("storage_sizes",{}) if version>=18 else {}
	if not raw_sizes is Dictionary:return false
	var loaded_sizes: Dictionary={}
	for kind in ["locker", "preparation"]:
		if raw_sizes.has(kind):loaded_sizes[kind]=raw_sizes[kind]
	for kind in loaded_sizes:
		var dimensions: Variant=loaded_sizes[kind]
		if kind not in ["locker","preparation"]:continue
		if not dimensions is Array or dimensions.size()!=2 or not valid_index(dimensions[0],1,16) or not valid_index(dimensions[1],1,16):return false
	# Saves before capacity snapshots used fixed defaults, even if content differed.
	for legacy in [["locker",LOCKER],["preparation",PREPARATION]]:
		if not loaded_sizes.has(legacy[0]):loaded_sizes[legacy[0]]=[legacy[1].x,legacy[1].y]
	if loaded_sizes.has("locker") and int(loaded_sizes.locker[0]) < LOCKER.x or int(loaded_sizes.locker[1]) < LOCKER.y:
		loaded_sizes.locker = [maxi(int(loaded_sizes.locker[0]), LOCKER.x), maxi(int(loaded_sizes.locker[1]), LOCKER.y)]
	var loaded_backpack: Dictionary={}
	var loaded_pocket: Dictionary={"entries":[]}
	if version>=20:
		if not data.get("backpack_item") is Dictionary:return false
		if not data.backpack_item.is_empty():
			var checked:=read_cargo([data.backpack_item],Vector2i(3,4), version < 23)
			if checked.is_empty() or not Equipment.is_storage(checked.entries[0].kind,ITEM_DEFINITIONS):return false
			loaded_backpack=checked.entries[0]
		loaded_pocket = read_cargo(data.get("pocket"), EQUIPMENT_ROW if version >= 22 else Vector2i(2,2), version < 23)
		if loaded_pocket.is_empty():return false
		if version >= 23:
			for item in loaded_pocket.entries:
				if not Equipment.pocket_slot(item.kind, Vector2i(item.x,item.y), item.rotated): return false
	var loaded_bag := read_cargo(data.get("bag"), Equipment.capacity(loaded_backpack,ITEM_DEFINITIONS) if version>=20 else LARGE if data.wide else SMALL, version < 23)
	var loaded_locker := read_cargo(data.get("locker"),Vector2i(loaded_sizes.locker[0],loaded_sizes.locker[1]) if loaded_sizes.has("locker") else LOCKER, version < 23)
	if loaded_bag.is_empty() or loaded_locker.is_empty():
		return false
	var loaded_preparation := read_cargo(data.get("preparation"),Vector2i(loaded_sizes.preparation[0],loaded_sizes.preparation[1]) if loaded_sizes.has("preparation") else PREPARATION, version < 23) if version >= 17 else {"entries":[]}
	if loaded_preparation.is_empty():return false
	if version>=19:
		if not data.get("technologies",{}) is Dictionary:return false
		for key in data.get("technologies",{}):
			if not (key is String or key is StringName) or not valid_index(data.technologies[key],0,100):return false
	var loaded_active := {}
	if version >= 16:
		var raw_active: Variant = data.get("active_item")
		if not raw_active is Dictionary: return false
		if not raw_active.is_empty():
			if not ITEM_DEFINITIONS.has(raw_active.get("kind")) or not raw_active.get("rotated") is bool: return false
			var active_bounds := Vector2i(2,2) if version>=20 else footprint(raw_active.kind,raw_active.rotated)
			var active_check := read_cargo([raw_active],active_bounds, version < 23)
			if active_check.is_empty() or active_check.entries.size() != 1: return false
			loaded_active = active_check.entries[0]
	var flags: Dictionary = data.get("content_flags", {}) if data.get("content_flags", {}) is Dictionary else {}
	if not valid_index(flags.get(Refresh.DEPARTURES, 0), 0, 2147483647): return false
	var cargo_to_check := [loaded_bag.entries, loaded_pocket.entries, loaded_locker.entries, loaded_preparation.entries, [loaded_backpack]]
	var furniture: Variant = data.get("furniture_storage", {})
	if not furniture is Dictionary: return false
	for records in furniture.values():
		var stored := read_cargo(records, Vector2i(16, 16), true)
		if stored.is_empty(): return false
		cargo_to_check.append(stored.entries)
	var issue := Recovery.validate_save(self, flags, cargo_to_check, loaded_active)
	if not issue.is_empty():
		push_warning("存档检查站数据异常：" + issue)
		return false
	inventory.assign(loaded_bag.entries)
	pocket.assign(loaded_pocket.entries)
	backpack_item=loaded_backpack
	locker.assign(loaded_locker.entries)
	preparation.assign(loaded_preparation.entries)
	storage_sizes=loaded_sizes
	technologies=data.get("technologies",{}).duplicate()
	active_item = loaded_active
	if version < 23 and not _resize_old_tools(int(version)): return false
	if not restore_legacy_storage(data.get("furniture_storage",{})):return false
	# The cabin computer is a fixed terminal, not portable loot.
	for cargo in [locker, inventory, preparation, pocket]:
		for i in range(cargo.size() - 1, -1, -1):
			if cargo[i].kind == "computer": cargo.remove_at(i)
	if active_item.get("kind") == "computer": active_item.clear()
	# Reissue runtime IDs across both grids after validating the saved placements.
	next_id = 1
	for entry in inventory+pocket+all_base_cargo()+([active_item] if not active_item.is_empty() else [])+([backpack_item] if not backpack_item.is_empty() else []):
		entry.id = next_id
		next_id += 1
	if version<20:
		if data.wide:
			if active_item.get("kind","")=="large_backpack":backpack_item=active_item;active_item={}
			for cargo in all_cargo_arrays():
				for entry in cargo:
					if backpack_item.is_empty() and entry.kind=="large_backpack":backpack_item=entry;cargo.erase(entry);break
			if backpack_item.is_empty():backpack_item=make_entry("large_backpack",Vector2i.ZERO,false)
		else:backpack_item=make_entry("small_backpack",Vector2i.ZERO,false)
		if not active_item.is_empty() and not item_within_bounds(active_item,Vector2i(2,2)):
			var old_active:=active_item;active_item={}
			var stored:=false
			for target in ["bag","preparation","locker"]:
				var space:=first_free_placement(old_active.kind,target)
				if not space.is_empty():old_active.x=space.cell.x;old_active.y=space.cell.y;old_active.rotated=space.rotated;entries(target).append(old_active);stored=true;break
			if not stored:
				var dimensions:=grid_size("preparation")
				while not stored and dimensions.y<16:
					dimensions.y+=1;storage_sizes.preparation=[dimensions.x,dimensions.y]
					var space:=first_free_placement(old_active.kind,"preparation")
					if not space.is_empty():old_active.x=space.cell.x;old_active.y=space.cell.y;old_active.rotated=space.rotated;preparation.append(old_active);stored=true
			if not stored:return false
	if version < 17: give_preparation_tools()
	carriage_count = int(data.carriage_count) if version >= 4 else 1
	base_name = str(data.get("base_name", "未命名基地"))
	# 旧档停在封闭区间时免费回到起点，已用充电配额等历史数据仍可读取。
	station = START_STATION if data.station in Rail.LINE_AVAILABILITY.closed_stations else data.station
	wide_bag = data.wide
	account = balance
	day = int(data.day)
	auto_repair_level = int(data.get("auto_repair_level", 0))
	if version >= 3:
		car_power = float(data.car_power)
		world_seed = int(data.world_seed)
		charger_used = data.charger_used.duplicate()
	else:
		car_power = CAR_START_POWER
		world_seed = hash([station, day, account]) & 0xffffffff
		charger_used.clear()
	end_trip(false)
	collected.clear()
	market_usage.clear()
	story = progress.duplicate(true)
	vehicle_totals.clear()
	vehicle_removed = removed.duplicate(true)
	for id in daily: collected[id] = [0]
	content_flags = flags.duplicate(true)
	Recovery.restore_delivery(self)
	checkpoint_notice = ""
	flashlight_drain = 0.0
	restore_vitals({} if needs_upgrade else data)
	if needs_upgrade:
		give_starter_supplies()
	if version < 22 and not _migrate_equipment(int(data.get("installed_charge", NO_CELL))): return false
	sync_carried_tools()
	return true

func valid_index(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is float or value is int) and is_finite(value) and value == floor(value) and value >= minimum and value <= maximum

func read_cargo(raw: Variant, bounds: Vector2i, legacy_sizes := false) -> Dictionary:
	var result := _decode_cargo(raw, bounds, ITEM_DEFINITIONS)
	if not result.is_empty() or not legacy_sizes: return result
	# Check old coordinates against the former footprints before relocating larger items.
	var former := ITEM_DEFINITIONS.duplicate()
	for kind in ["wrench", "steel_plate", "large_backpack"]:
		var old_item := preload("res://scripts/items/item_definition.gd").new()
		old_item.inventory_size = {"wrench":Vector2i(1,2), "steel_plate":Vector2i(3,1), "large_backpack":Vector2i(2,2)}[kind]
		former[kind] = old_item
	return _decode_cargo(raw, bounds, former)

func _decode_cargo(raw: Variant, bounds: Vector2i, definitions: Dictionary) -> Dictionary:
	if not raw is Array:
		return {}
	var cargo: Array[Dictionary] = []
	for entry in raw:
		if not entry is Dictionary or not ITEM_DEFINITIONS.has(entry.get("kind")) or not entry.get("rotated") is bool:
			return {}
		if not valid_index(entry.get("x"), -8, bounds.x - 1) or not valid_index(entry.get("y"), -8, bounds.y - 1):
			return {}
		if not entry.get("mirrored",false) is bool:return {}
		var cell := Vector2i(int(entry.x), int(entry.y))
		if not Storage.fits(definitions,cargo,bounds,Rect2i(),-1,Storage.cells(definitions,entry)):
			return {}
		var restored := {"id": 0, "kind": ItemCatalog.runtime_id(entry.kind), "x": cell.x, "y": cell.y, "rotated": entry.rotated,"mirrored":entry.get("mirrored",false)}
		if entry.has("loot_source"):
			if not Refresh.valid_source(entry.loot_source): return {}
			restored.loot_source = entry.loot_source
		if ItemCatalog.runtime_id(entry.kind) == "aaa":
			if not valid_index(entry.get("charge"), 0, FULL_CHARGE):
				return {}
			restored.charge = int(entry.charge)
		if restored.kind == "flashlight":
			var cell_charge: Variant = entry.get("cell_charge", NO_CELL)
			if not valid_index(cell_charge, NO_CELL, FULL_CHARGE): return {}
			restored.cell_charge = int(cell_charge)
			if entry.has("cell_source"):
				if cell_charge == NO_CELL or not Refresh.valid_source(entry.cell_source): return {}
				restored.cell_source = entry.cell_source
		cargo.append(restored)
	return {"entries": cargo}

# Home layout and costs live in the saved game state, not in scene instances.
func travel_cost_per_stop() -> int:
	return TRAVEL_COST_PER_STOP + (carriage_count - 1) * EXTRA_TRAVEL_COST

func daily_power_cost() -> float:
	return COMPUTER_DAILY_COST + (carriage_count - 1) * EXTRA_DAILY_COST

func can_edit_home() -> bool:
	return not trip_active and game_over_reason.is_empty()

func material_count(kind: String) -> int:
	kind = ItemCatalog.runtime_id(kind)
	var count := 0
	for entry in inventory + pocket + all_base_cargo():
		if entry.kind == kind:
			count += 1
	return count

func expansion_problem() -> String:
	if not can_edit_home():
		return "当前不能扩建车厢。"
	if carriage_count >= MAX_CARRIAGES:
		return "已达到 %d 节车厢上限。" % MAX_CARRIAGES
	for kind in EXPANSION_COST:
		if material_count(kind) < EXPANSION_COST[kind]:
			return "扩建材料不足：%s。" % item_name(kind)
	return ""

func expand_carriage() -> String:
	var problem := expansion_problem()
	if not problem.is_empty():
		return problem
	# Check the whole recipe first, then consume each unique entry once.
	for kind in EXPANSION_COST:
		var remaining: int = EXPANSION_COST[kind]
		for cargo in all_cargo_arrays():
			for index in range(cargo.size() - 1, -1, -1):
				if remaining > 0 and cargo[index].kind == kind:
					cargo.remove_at(index)
					remaining -= 1
	carriage_count += 1
	return ""

func equip_active(id: int, source: String = "bag") -> String:
	if trip_active and is_base_container(source):return "探索中不能访问基地仓库。"
	var incoming:=picked(source,id)
	if incoming.is_empty():return "物品已失效。"
	var item:=incoming.duplicate(true);item.x=0;item.y=0
	var fitting:=Equipment.pack(self,[item],Vector2i(2,2))
	if fitting.is_empty():return "该物品的实际占位超出2×2主动格。"
	var placed:Dictionary=fitting.entries[0]
	var selection: Dictionary={"source":source,"id":id,"rotated":placed.rotated,"mirrored":placed.get("mirrored",false)}
	var cell:=Vector2i(placed.x,placed.y)
	var result:=Equipment.plan(self,selection,"active",cell)
	if result.has("error"):return result.error
	return "" if Equipment.apply(self,selection,"active",cell) else "无法装备。"

func unequip_active() -> String:
	if active_item.is_empty(): return "主动位为空。"
	var placement := first_free_placement(active_item.kind,"bag",active_item.get("mirrored",false))
	if placement.is_empty(): return "背包没有足够空间。"
	active_item.x = placement.cell.x; active_item.y = placement.cell.y; active_item.rotated = placement.rotated
	inventory.append(active_item)
	active_item = {}
	return ""

func use_active() -> String:
	if active_item.is_empty(): return "主动位为空，可在背包中装备道具。"
	if not game_over_reason.is_empty(): return "当前无法使用主动道具。"
	if active_item.kind == "aaa":
		return "点开装备栏里的手电筒，将七号电池拖入电池槽。"
	var capability: String = TOOL_CAPABILITIES.get(active_item.kind,"")
	if capability == "light":return toggle_flashlight()
	if capability == "wrench": return equip_wrench()
	if Equipment.is_storage(active_item.kind,ITEM_DEFINITIONS):return "请将储物类物品拖入背包位置装备后再使用储物空间。"
	if capability=="crowbar":return "该工具在携带时自动生效。"
	var action: String = ItemCatalog.definition(active_item.kind).get("active_use",{}).get("action","none")
	match action:
		"heal":
			if health >= 100: return "当前无需医疗。"
			health = minf(100,health+float(ItemCatalog.definition(active_item.kind).get("active_use",{}).get("amount",25)))
		_: return "这件道具没有主动使用效果。"
	active_item = {}
	return ""

## Quick actions share the same masks, clocks and ownership rules as drag placement.
func auto_place(selection:Dictionary,target:String)->String:
	if selection.is_empty():return "请先选择物品。"
	var entry:=picked(selection.get("source",""),int(selection.get("id",-999)))
	if entry.is_empty():return "物品已失效。"
	var placement:=first_free_placement(entry.kind,target,selection.get("mirrored",entry.get("mirrored",false)))
	if placement.is_empty():return "目标容器没有足够空间。"
	var choice:=selection.duplicate();choice.rotated=placement.rotated
	return "" if place(choice,target,placement.cell) else "当前不能放置到该容器。"

func sort_container(container:String)->String:
	if not valid_container(container) or container in ["battery","active"] or (trip_active and (is_base_container(container) or remaining_ms()==0)):return "当前不能整理该容器。"
	var original: Array[Dictionary]=entries(container)
	var result:=Equipment.pack_pocket(self,original) if container=="pocket" else Storage.pack(ITEM_DEFINITIONS,original,grid_size(container),false)
	if result.is_empty():return "暂时无法整理为更紧凑布局，原摆放已保留。"
	original.assign(result.entries)
	return ""


# Fixed sockets replace the free-form equipment row. Never discard displaced cargo.
func _resize_old_tools(version: int) -> bool:
	if not backpack_item.is_empty() and not item_within_bounds(backpack_item, grid_size("backpack")):
		backpack_item.x = 0
		backpack_item.y = 0
		backpack_item.rotated = false
		if not item_within_bounds(backpack_item, grid_size("backpack")): return false
	var displaced: Array[Dictionary] = []
	for container in ["locker","preparation","bag"]:
		var cargo := entries(container)
		var packed := Equipment.pack(self,cargo,grid_size(container))
		if packed.is_empty():
			for item in cargo.duplicate():
				if item.kind in ["wrench","steel_plate","large_backpack"]:
					displaced.append(item)
					cargo.erase(item)
		else:
			cargo.assign(packed.entries)
	var old_pocket := pocket.duplicate()
	pocket.clear()
	for item in old_pocket:
		if not _restore_item(item, ["pocket","locker","bag","preparation"]): return false
	if active_item.get("kind") == "wrench":
		if not _restore_item(active_item, ["pocket","bag","locker","preparation"]): return false
		active_item = {}
	elif version >= 20 and not active_item.is_empty() and not item_within_bounds(active_item, Vector2i(2,2)):
		# Older active slots could hold the previous, smaller backpack footprint.
		if not _restore_item(active_item, ["bag","locker","preparation"]): return false
		active_item = {}
	for item in displaced:
		if not _restore_item(item, ["locker","bag","preparation"]): return false
	for item in preparation.duplicate():
		if item.kind == "wrench" and _restore_item(item, ["locker"]): preparation.erase(item)
	return true

# Pre-v22 saves used an independent battery. Preserve its exact charge.
func _migrate_equipment(old_charge: int) -> bool:
	for item in preparation.duplicate():
		if item.kind == "flashlight" and _restore_item(item, ["locker","bag"]):
			preparation.erase(item)
	if active_item.get("kind") == "flashlight" and _restore_item(active_item, ["pocket","locker","bag"]):
		active_item = {}
	if active_item.get("kind") == "aaa" and _restore_item(active_item, ["bag","locker","preparation"]):
		active_item = {}
	if old_charge != NO_CELL:
		if not equipped_flashlight().is_empty():
			installed_charge = old_charge
		else:
			var cell := make_entry("aaa", Vector2i.ZERO, false)
			cell.charge = old_charge
			if not _restore_item(cell, ["locker","bag","pocket","preparation"]): return false
	return true

func _restore_item(item: Dictionary, destinations: Array) -> bool:
	for target in destinations:
		if target == "pocket" and item.kind == "flashlight" and not equipped_flashlight().is_empty(): continue
		var space := first_free_placement(item.kind, target, item.get("mirrored",false))
		if space.is_empty(): continue
		item.x = space.cell.x
		item.y = space.cell.y
		item.rotated = space.rotated
		entries(target).append(item)
		return true
	return false

func give_preparation_tools(new_game := false) -> void:
	for kind in TOOL_CAPABILITIES:
		if new_game and kind == "wrench": continue
		if kind in ["flashlight","wrench"]:
			if supply_count(kind) == 0: add_supply(kind, "locker")
		else:
			add_supply(kind, "preparation")

func cargo_has_tool(cargo: Array[Dictionary], capability: String) -> bool:
	for entry in cargo:
		if TOOL_CAPABILITIES.get(entry.kind,"") == capability:return true
	return false

func carried_tools() -> Dictionary:
	var result := {}
	var carried: Array[Dictionary]=inventory.duplicate()
	carried.append_array(pocket)
	if not active_item.is_empty():carried.append(active_item)
	result.light = not equipped_flashlight().is_empty()
	for capability in ["crowbar","wrench"]:result[capability]=cargo_has_tool(carried,capability)
	result.wide=bag_size()==LARGE
	return result

func sync_carried_tools() -> void:
	var carried := carried_tools()
	wide_bag=bag_size()==LARGE
	if trip_active and gear.get("inventory_tools",false):
		gear.merge(carried,true)
	if trip_active:
		gear.wrench = has_wrench()
		gear.wrench_equipped = cargo_has_tool(pocket, "wrench")
	if not carried.light: flashlight_on = false


func storage_containers() -> Array:
	return ["locker","preparation"]

func storage_capacity_snapshot() -> Dictionary:
	var result:=storage_sizes.duplicate(true)
	for container in storage_containers():
		var kind: String=container
		var dimensions:=grid_size(container)
		result[kind]=[dimensions.x,dimensions.y]
	return result

func all_cargo_arrays() -> Array:
	var result: Array=[inventory,pocket]
	for container in storage_containers():result.append(entries(container))
	return result

func all_base_cargo() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for container in storage_containers():result.append_array(entries(container))
	return result

func is_base_container(container: String) -> bool:
	return container in storage_containers()

func valid_container(container: String, source: bool=false) -> bool:
	return container in (["bag","battery","active","backpack","pocket"] if source else ["bag","battery","active","backpack","pocket"]) or container in storage_containers() or (source and container=="ground")

func technology_level(id: String) -> int:
	return auto_repair_level if id=="auto_repair" else int(technologies.get(id,0))

func restore_legacy_storage(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	for records in raw.values():
		var cargo := read_cargo(records, Vector2i(16, 16), true)
		if cargo.is_empty():
			return false
		for item: Dictionary in cargo.entries:
			var placed := false
			for target in ["preparation", "locker", "bag"]:
				var available := first_free_placement(item.kind, target, item.mirrored)
				if not available.is_empty():
					item.x = available.cell.x
					item.y = available.cell.y
					item.rotated = available.rotated
					entries(target).append(item)
					placed = true
					break
			if not placed:
				return false
	return true
