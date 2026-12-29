extends SceneTree
## Use Home's normal inputs and walking collisions, including both approaches to the collapsed hall.
## METRO_XH_ROUTE=direct/cars/deep runs at wall-clock speed. Default is a fast regression.
const District = preload("res://scenes/exploration/authored/street_district.tres")
const Piece = preload("res://scripts/exploration/street_piece.gd")
const JP := "street_jiangpu_road"
const YARD := "street_xh_yard"
const LOBBY := "street_xh_lobby"
const WAITING := "street_xh_waiting"
const BRIDGE := "street_xh_bridge"

const Recovery = preload("res://scripts/core/medicine_recovery.gd")
var ordered := OS.get_environment("METRO_XH_ORDER") == "normal" or "--ordered" in OS.get_cmdline_user_args()
var h
var s
var g
var failures := 0
var checks := 0
var route := OS.get_environment("METRO_XH_ROUTE")
var shots := OS.get_environment("METRO_CAPTURE_DIR")
var real_time := not route.is_empty()
var search := route != "direct"
var deep := route in ["", "deep"]
var start_ms: int
var paused_ms := 0
var renewed := 0
var at_start: float
var removed: Dictionary
var taken := -1

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)

func photo(label: String) -> void:
	if shots.is_empty(): return
	if label in ["05_shop", "held", "claim", "confirm", "give", "claimed"]:
		await create_timer(1.0).timeout
		await create_timer(0.6).timeout
		for i in 360:
			if h.quest_toast.current.is_empty() and h.quest_toast.pending.is_empty(): break
			h.quest_toast.dismiss()
			await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	check(picture.get_size() == Vector2i(1280, 720), "capture resolution")
	check(picture.save_png(shots.path_join(label + ".png")) == OK, label)

func item(container: String, kind: String) -> Dictionary:
	for e in s.entries(container):
		if e.kind == kind: return e
	return {}

func stock() -> int:
	return s.market_offer("stock", "suit_cell").get("remaining", -1)

func shopping() -> void:
	var cell: Dictionary = s.market_offer("stock", "suit_cell")
	var aaa: Dictionary = s.market_offer("stock", "aaa")
	print("JP offers ", cell, " aaa ", aaa)
	check(stock() == 4 and cell.price == 30 and aaa.remaining == 5, "local stock and reference prices")
	for stop in District.station_scenes():
		if stop != "江浦路":
			check(s.market_offer("stock", "suit_cell", stop).is_empty(), "no new cells at " + stop)
	h.show_map()
	h.map_scene.select_station("江浦路")
	await process_frame
	var names := []
	for row in h.map_scene.find_child("StockList", true, false).get_children():
		if row is HBoxContainer: names.append(row.get_child(0).text)
	print("JP map ", names)
	check(s.item_name("suit_cell") in names and s.item_name("aaa") in names, "map previews both batteries")
	h.map_scene.exit()
	await process_frame
	h.show_trade()
	await process_frame
	var shelf = h.view._shop_items_layer
	for kind in ["suit_cell", "aaa"]:
		var card = shelf.get_node("Shop_" + kind)
		check(card.selectable and card.item_texture != null, "live card " + kind)
		print("JP shelf ", card.tooltip_text.get_slice("\n", 0))
	await photo("05_shop")
	h.view.queue_buy("suit_cell")
	h.view.execute_trade()
	for frame in 300:
		await process_frame
		if not h.view._animating: break
	check(stock() == 3 and not item("locker", "suit_cell").is_empty(), "shop purchase to locker")
	h.show_cabin()
	h.show_trade()
	check(stock() == 3, "reopening preserves stock")
	h.show_cabin()
	check(s.auto_place({"source":"locker", "id":item("locker", "suit_cell").id}, "bag").is_empty(), "move purchased cell to bag")
	var quote: Dictionary = s.commit_container_trade(["suit_cell", "aaa"], [], "bag")
	check(quote.problem.is_empty() and stock() == 2 and s.market_offer("stock", "aaa").remaining == 4, "direct bag purchase")
	check(s.commit_container_trade(["suit_cell", "suit_cell"], [], "locker").problem.is_empty(), "buy last two")
	check(stock() == 0 and not s.commit_container_trade(["suit_cell"], [], "bag").problem.is_empty(), "fifth cell refused")
	print("JP sold out ", s.market_offer("stock", "suit_cell"))
	if not deep:
		for i in 2: check(s.auto_place({"source":"bag", "id":item("bag", "suit_cell").id}, "locker").is_empty(), "leave spare on train")

func walk(x: float) -> void:
	var target := x
	if g.active_garage != null: target += g.active_garage.position.x
	var last := Time.get_ticks_usec()
	for step in 5000:
		var dist: float = target - g.player_x
		if absf(dist) < 1: break
		var dt := 0.08
		if real_time:
			await process_frame
			var now := Time.get_ticks_usec()
			dt = minf((now-last) / 1000000.0, 0.1)
			last = now
		var before: float = g.player_x
		g.move_horizontal(signf(dist), minf(dt, absf(dist) / g.world_hero.walk_speed))
		if is_equal_approx(g.player_x, before): break
		if real_time: g._process(dt)
	check(absf(target-g.player_x) < 1.1, "reach %s, stopped at %s on %s" % [target, g.player_x, g.active_area().name])
	g.move_horizontal(0.0, 0.01)
	g.refresh_scene()
	h.update_surface_position()

func cross_link(x: int, pair: String, dest: String, landing: int) -> void:
	await walk(x)
	var selected: Dictionary = g.interaction()
	check(selected.has("piece") and selected.piece.pair_id == "xh_" + pair, "focus " + pair)
	var deadline: int = s.trip_deadline_ms
	var cargo: Array = s.inventory.duplicate(true)
	var pocket: Array = s.pocket.duplicate(true)
	key(KEY_E)
	check(g.current_street.identity() == dest and absf(g.player_x-landing) < 0.5 and g.interaction().is_empty(), "landing " + pair)
	check(s.trip_active and s.trip_deadline_ms == deadline and s.inventory == cargo and s.pocket == pocket, "preserve trip " + pair)
	check(s.gear.deposit == 200 and s.account == at_start and s.station == "江浦路" and stock() == 0, "no settlement " + pair)
	check(not g.station_cells.has(g.current_street.minimap_cell) or dest == JP, "station markers " + pair)
	if taken >= 0: check(s.ground_kind(taken).is_empty(), "no respawn")
	print(pair, " → ", dest, " x=", g.player_x, " left=", s.remaining_ms())

func car(x: int, suffix: String) -> void:
	await walk(x)
	if suffix == "c": await photo("extra_surgery")
	var id: String = g.nearby_vehicle()
	check(id.ends_with("xh_car_" + suffix), "vehicle id " + id)
	key(KEY_E)
	check(is_instance_valid(h.vehicle_panel), "open vehicle " + suffix)
	if real_time: await create_timer(1.0).timeout
	var n: int = s.vehicle_remaining(id, "bolts")
	h.take_vehicle_part(id, "bolts")
	h.close_vehicle()
	check(n > 0 and s.vehicle_remaining(id, "bolts") == n-1, "remove one bolt " + id)
	removed[id] = n-1

func replace_cell() -> void:
	var old := item("bag", "suit_cell").duplicate()
	var before: int = s.remaining_ms()
	key(KEY_C)
	var entry: Dictionary = s.find_entry("bag", old.id)
	print("C ", before, " -> ", s.remaining_ms(), " ", entry)
	check(entry.kind == "old_suit_cell" and old.x == entry.x and old.y == entry.y, "same cell and ID")
	check(before < 90000 and s.remaining_ms() > 89500 and s.remaining_ms() <= 90000 and s.trip_limit() == 90, "refill not stack")
	renewed += 90000-before

func basement(shortcut: bool) -> void:
	await walk(3510)
	var remaining: int = s.remaining_ms()
	key(KEY_E)
	var t := Time.get_ticks_msec()
	check(g.active_garage != null and g.active_garage.street_id == "xh_b1" and s.sheltered_ms > 0, "sheltered downstairs")
	check(is_equal_approx(g.player_x, 360) and g.interaction().is_empty(), "B1 landing")
	var lamp_before: int = s.installed_charge
	check(not g.is_bright() and not g.active_garage.allow_momo_meeting, "dark, no unrelated encounter")
	if shortcut:
		key(KEY_1)
		check(s.flashlight_on, "installed battery lights B1")
		await walk(742)
		if not real_time: g._process(1.5)
		if not shots.is_empty(): await create_timer(3.1).timeout
		await photo("extra_passage")
		await walk(1100)
		check(g.interaction().is_empty(), "6号口 submerged")
		await walk(1770)
		if not real_time:
			g._process(1.5)
			if not shots.is_empty(): await create_timer(0.35).timeout
		await photo("04_b1")
		await walk(2200)
		await photo("b1_med")
		check(g.interaction().get("piece") == g.active_garage.get_node("Middle/xh_b1_med_01"), "B1 transfer case prompt")
		key(KEY_E)
		check(not s.Recovery.locate(s, s.Recovery.DRUG, true).is_empty() and g.interaction().is_empty(), "E takes only one box")
		key(KEY_1)
		if real_time: check(s.installed_charge < lamp_before, "beam drains installed cell in shelter")
	await walk(2680 if shortcut else 140)
	if not real_time: await create_timer(0.15).timeout
	check(abs(s.remaining_ms()-remaining) < 60 and h.story.active_id.is_empty(), "time suspended, no introduction")
	var pack: Array = s.inventory.duplicate(true)
	var kit: Array = s.pocket.duplicate(true)
	key(KEY_E)
	check(pack == s.inventory and kit == s.pocket, "B1 exit preserves items and remaining battery")
	paused_ms += Time.get_ticks_msec() - t
	check(g.active_garage == null and absf(g.player_x - (610 if shortcut else 3350)) < 0.1 and g.interaction().is_empty(), "exit landing")
	check(s.sheltered_ms < 0 and abs(s.remaining_ms()-remaining) < 100, "resume remaining time")
	print("B1 shortcut=", shortcut, " before=", remaining, " after=", s.remaining_ms(), " pause=", Time.get_ticks_msec()-t)
func original_street() -> void:
	# Walk straight past the entrance. Both loose items and both old destinations must win their own focus.
	var street = g.current_street
	for point in [[1175, "dressing"], [1450, "road_water"], [2220, "walk_tj_jp"], [3030, "garage"], [3724, "shop"], [180, "walk_fs_jp"]]:
		await walk(point[0])
		var piece = g.interaction().get("piece")
		check(g.current_street == street and piece != null and point[1] in [piece.stable_id, piece.pair_id], "Jiangpu street focus " + point[1])
		if point[1] == "shop": check(piece.title == "便民药房", "original pharmacy")
		if point[1] == "garage":
			key(KEY_E)
			check(g.active_garage == street.get_node("Middle/地库"), "original garage")
			await walk(692)
			key(KEY_E)
			check(g.active_garage == null and g.current_street == street, "return from original garage")
	check(g.station_nodes["江浦路"].get_parent().get_parent() == street, "original station retains its mapping")

func inspect_hospital() -> void:
	for id in [YARD, LOBBY, WAITING, BRIDGE]:
		var room = g.rooms[id]
		check(not room.allow_momo_meeting and not g.station_cells.has(room.minimap_cell), "no station or first meeting " + id)
		for piece in g.room_pieces[room]:
			if piece.kind == Piece.Kind.LINK:
				var other: Array = g.destination(piece)
				check(other.size() == 2 and piece.other_street_id == other[0].identity(), "paired link " + piece.name)
	var b1 = g.rooms[LOBBY].get_node("Middle/地库")
	var box = b1.get_node("Middle/xh_b1_med_01")
	check(box is Piece and box.position == Vector2(2200, 375) and box.kind == Piece.Kind.PICKUP and box.item_kind == s.Recovery.DRUG, "single B1 transfer case pickup")
	check(g.room_pieces[b1].size() == 3 and s.trip_loot.count(s.Recovery.DRUG) == 1, "one medicine and two exits in B1")
	for door in g.room_pieces[b1]:
		if door != box: check(door.kind == Piece.Kind.GARAGE_EXIT, "only the two exits beside the medicine")
	check(b1.get_node("Middle/疏散梯").get_node(b1.get_node("Middle/疏散梯").exit_landing) == g.rooms[LOBBY].get_node("Middle/WestLanding"), "west egress")


func travel(destination: String) -> void:
	var steps: int = s.Rail.route(s.station, destination).size() - 1
	check(s.travel_to(destination, steps), "travel to " + destination)
	h.show_cabin()

func meeting() -> void:
	travel("抚顺路")
	s.mark_story("online")
	s.mark_story("appointment")
	var rule: Dictionary = h.story.choose_event("cabin")
	check(rule.get("id") == "I01", "appointment selects I01 at clinic")
	if rule.get("id") != "I01": return
	h.story.begin(rule)
	h.story.advance()
	check(s.has_story("meeting") and s.has_story("done/I01") and not Recovery.locate(s, Recovery.permit(), true).is_empty(), "meeting gives real certificate")

func press_service(title: String) -> void:
	for button in h.view._demand_list.find_children("*", "Button", true, false):
		if button.text == title:
			check(button.is_visible_in_tree(), "visible " + title)
			if shots.is_empty():
				button.pressed.emit()
				return
			# 3840 design surface presented through the trade SubViewport.
			var center: Vector2 = button.get_global_rect().get_center() * Vector2(root.size) / Vector2(button.get_viewport().size)
			var motion := InputEventMouseMotion.new()
			motion.position = center
			root.push_input(motion, true)
			for down in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = center
				click.pressed = down
				root.push_input(click, true)
				await process_frame
			return
	check(false, "missing " + title)

func delivery() -> void:
	if not ordered:
		check(Recovery.held_at(s) == "江浦路" and Recovery.locate(s, Recovery.DRUG).is_empty() and not s.has_story("meeting"), "early recovery held by actual checkpoint")
		meeting()
		travel("江浦路")
		h.use_hotspot("trade")
		await photo("claim")
		await press_service("凭证领取暂存药品")
		await photo("claimed")
		h.show_cabin()
	else:
		check(s.checkpoint_notice.contains("已核销"), "certified extraction notice")
	check(Recovery.released(s) and Recovery.locate(s, Recovery.permit()).is_empty(), "one cleared box, certificate consumed")
	travel("抚顺路")
	h.use_hotspot("trade")
	await photo("give")
	await press_service("交给医生 · 氯巴占片")
	await photo("confirm")
	await press_service("取消")
	if not shots.is_empty(): await create_timer(0.2).timeout
	check(Recovery.can_deliver(s), "cancelling delivery preserves box")
	await press_service("交给医生 · 氯巴占片")
	if not shots.is_empty(): await create_timer(0.2).timeout
	var before: float = s.account
	await press_service("确认交付")
	check(Recovery.reward_pending(s) and s.content_flags[Recovery.DAY] == s.day and Recovery.locate(s, Recovery.DRUG).is_empty() and s.account == before, "delivery once and leave reward pending")
	print("HOSPITAL ROUTE ", "ordered" if ordered else "early", " day=", s.day)

func run() -> void:
	root.size = Vector2i(1280,720)
	h = load("res://scenes/game/home.tscn").instantiate()
	h.set_meta("content_preview", true)
	root.add_child(h)
	if h.screen == "rules": h.dismiss_rules()
	await process_frame
	s = h.state
	s.station = "江浦路"
	s.account = 4000
	s.car_power = 300
	s.auto_repair_level = 1
	s.mark_story("independent")
	s.mark_story("done/D01")
	if ordered:
		h.story.start()
		meeting()
		travel("江浦路")
	check(District.issues().is_empty() and District.station_scenes().size() == 8 and District.editor_scenes().size() == 12, "catalog")
	await shopping()
	check(s.place({"source":"locker","id":item("locker","flashlight").id,"rotated":false}, "pocket", Vector2i.ZERO) and s.replace_battery().is_empty(), "install light and battery")
	check(s.auto_place({"source":"locker","id":item("locker","wrench").id}, "bag").is_empty() and s.equip_wrench().is_empty(), "wrench")
	h.story.start()
	h.use_hotspot("gear")
	h.choose_gear("heavy", true)
	start_ms = Time.get_ticks_msec()
	h.confirm_departure()
	at_start = s.account
	await process_frame
	g = h.surface_block
	g.set_process(false)
	check(g.warnings.is_empty() and g.station_nodes.size()==8 and g.passages.size()==14, "graph")
	check(absf(g.player_x-571) < 1 and not g.current_street.has_node("Middle/建筑1"), "station and old room removal")
	print("started ", route, " speed=", g.world_hero.walk_speed, " remaining=", s.remaining_ms())
	inspect_hospital()
	await photo("01_jiangpu")
	await cross_link(1000, "gate", YARD, 1270)
	await photo("02_yard")
	if search:
		await car(530,"a")
		await car(2640,"b")
		if deep:
			await walk(3165)
			var pickup = g.interaction().piece
			taken = g.loot_slots[pickup]
			check(s.ground_kind(taken) == "meds", "single relocated ordinary pack")
			key(KEY_E)
			check(s.ground_kind(taken).is_empty(), "ordinary pack collected")
		await car(3870,"c")
		if deep: replace_cell()
	await cross_link(2040,"peds",LOBBY,390)
	if not real_time:
		g.move_horizontal(1, 16)
		check(absf(g.player_x-2172) < 1, "west blocked")
	await walk(1630)
	await photo("03_detour")
	await cross_link(1950,"west",WAITING,380)
	if deep:
		await walk(1030)
		await photo("extra_waiting")
		await walk(1981)
		check(g.interaction().piece.item_kind == "copper", "optional recovery")
		key(KEY_E)
	await cross_link(1750,"corridor",BRIDGE,380)
	await walk(754)
	if not shots.is_empty(): await create_timer(1.9).timeout
	await photo("extra_bridge")
	await cross_link(1630,"east",LOBBY,2720)
	if not real_time:
		g.move_horizontal(-1, 8)
		check(absf(g.player_x-2428) < 1, "east blocked")
		await basement(false)
	await basement(true)
	await cross_link(270,"peds",YARD,1920)
	for id in removed:
		check(s.vehicle_remaining(id, "bolts") == removed[id], "salvage persists " + id)
	await cross_link(1150,"gate",JP,880)
	if not real_time and shots.is_empty(): await original_street()
	await walk(535)
	check(g.interaction().piece.station_name == "江浦路" and s.remaining_ms() > 0, "return to station")
	print("ROUTE ", route, " wall_ms=", Time.get_ticks_msec()-start_ms, " used_ms=", 90000+renewed-s.remaining_ms(), " paused_ms=", paused_ms, " left_ms=", s.remaining_ms())
	key(KEY_E)
	var dialog = h.view.get_node("ConfirmExtractOverlay/ViewportContainer/Viewport/Root3840")
	var prior: Dictionary = s.save_data().duplicate(true)
	dialog.get_node("Modal/CancelBtn").pressed.emit()
	await process_frame
	check(s.trip_active and s.save_data() == prior and s.checkpoint_notice.is_empty(), "cancel extraction does not inspect")
	key(KEY_E)
	dialog = h.view.get_node("ConfirmExtractOverlay/ViewportContainer/Viewport/Root3840")
	dialog.get_node("Modal/OkBtn").pressed.emit()
	check(not s.trip_active and h.screen == "cabin" and s.station == "江浦路" and s.account == at_start+200, "extract with deposit")
	check(stock()==0, "no restock after trip")
	await photo("cleared" if ordered else "held")
	await delivery()
	travel("江浦路")
	s.next_day()
	print("JP next day ", s.market_offer("stock","suit_cell"))
	check(stock()==4, "daily refill")
	h.queue_free()
	await process_frame
	if not shots.is_empty():
		root.get_node("AudioManager").zone("")
		await create_timer(1.5).timeout
	print("XINHUA: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
