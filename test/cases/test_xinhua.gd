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
	if label in ["05_shop", "held", "claim", "confirm", "give", "claimed", "L02"]:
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
	if "J05" not in seen: await read_scene("J05")
	var lamp_before: int = s.installed_charge
	check(not g.is_bright() and not g.active_garage.allow_momo_meeting, "dark, no unrelated encounter")
	if shortcut:
		key(KEY_1)
		check(s.flashlight_on, "installed battery lights B1")
		if not real_time: g._process(1.5)
		if not shots.is_empty(): await create_timer(0.8).timeout
		await investigate(657,"J05-Notice")
		await walk(742)
		if not real_time: g._process(1.5)
		if not shots.is_empty(): await create_timer(3.1).timeout
		await photo("extra_passage")
		await investigate(1100,"J05-Passage")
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
		await read_scene("J06")
		choose("取消")
		check(Recovery.locate(s,Recovery.DRUG).is_empty() and not s.has_story("done/J06"),"cancel keeps box")
		if same:
			var added := []
			for bin in ["bag","pocket"]:
				while s.add_supply("aaa",bin): added.append(bin)
			key(KEY_E)
			await read_scene("J06")
			choose("拾取")
			await tick()
			check(h.story.active_id in ["", "PackFull"] and Recovery.locate(s,Recovery.DRUG).is_empty() and not s.has_story("done/J06"),"full cargo cannot start success")
			await read_scene()
			for bin in added: s.entries(bin).pop_back()
		if not visit:
			key(KEY_E)
			await read_scene("J06")
			choose("拾取")
			await read_scene("J06-A" if ordered else "J06-B")
			check(seen.has("J06-Forgot")==forget and s.has_story("meeting")==ordered,"route and forget")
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

var opts := OS.get_cmdline_user_args()
var fast := "--fast" in opts
var forget := "--forget" in opts
var early_install := "--install" in opts
var delayed := "--delayed" in opts
var same := "--same" in opts
var visit := "--visit" in opts
var late := "--late-reward" in opts
var no_child := "--solo" in opts
var menu := "--menu" in opts
var seen: Array[String] = []
const Quests = preload("res://scripts/core/quest_system.gd")

func tick() -> void:
	for i in 3: await process_frame

# Advance visible lines or the existing skip control. Stop at every real choice.
func read_scene(expect := "") -> void:
	await tick()
	var d = h.story
	if expect != "": check(d.active_id == expect, "wanted %s, got %s" % [expect,d.active_id])
	for n in 180:
		if d.ui.ending != null or d.active_id.is_empty() or d.ui.controls.visible: return
		var node: String = d.active_id
		if seen.is_empty() or seen[-1] != node:
			print("PLAY ", node)
			seen.append(node)
			if node in ["I01-A","I01-B","I02"]: check(not s.has_story("meeting"),"no early meeting")
			if node in ["I01-A","I01-B","J03","J05-Notice","J06-A","J06-B","K01-Held","K02","L03","MailBound","L01-Reward","M01"]:
				d.ui._finish_text()
				await photo(node)
		if d.current().style == "message":
			d.advance()
		elif fast and d.ui.style == "portrait":
			d.skip_portrait_lines()
		else:
			d.ui.proceed()
		if d.active_id == node and n == 179: check(false,"cannot advance " + node)

func choose(title: String) -> void:
	for button in h.story.ui.controls.get_children():
		if button is Button and button.text == title and button.is_visible_in_tree():
			button.pressed.emit()
			return
	check(false, "missing choice %s at %s" % [title, h.story.active_id])

func cabin_button(title: String) -> void:
	await tick()
	var b = h.story.ui.service
	check(b.text == title and b.is_visible_in_tree(), "cabin button " + title)
	if not b.is_visible_in_tree(): return
	var pos: Vector2 = b.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move, true)
	await process_frame
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.global_position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		root.push_input(click, true)

func investigate(x: int, id: String) -> void:
	await walk(x)
	key(KEY_E)
	await read_scene(id)

func contact(cid: String, id: String) -> void:
	h.show_computer()
	await tick()
	h.view._toggle_contact()
	var idx := 0 if cid == "xiao_a" else 1
	check(h.view._contacts[idx].unread and h.story.unread_chat(cid), "unread " + id)
	h.view._on_select_contact(idx)
	if id == "L02":
		h.story.advance()
		h.view._exit_chat_view()
		await tick()
		check(h.story.unread_chat(cid), "interruption preserves unread")
		if delayed:
			h.show_cabin()
			await reload_save()
			h.show_computer()
			await tick()
			h.view._toggle_contact()
		h.view._on_select_contact(idx)
		check(int(s.story["line"]) == 1, "resume message")
	await read_scene(id)
	if id == "L02": await photo("L02")
	check(not h.story.unread_chat(cid) and s.has_story("done/" + id), "read " + id)
	h.view._close_contact_and_notify()
	await tick()
	if h.screen == "computer": h.show_cabin()
	await tick()

func appointment() -> void:
	s.mark_story("online")
	s.mark_story("module")
	s.mark_story("contact/xinru")
	h.show_computer()
	h.story.begin({"id":"H06"})
	await read_scene("H06")
	check(s.has_story("appointment") and not s.has_story("meeting"),"H06 waits for close")
	h.view._close_contact_and_notify()
	await tick()
	if h.screen == "computer": h.show_cabin()

func meeting() -> void:
	if s.station != Recovery.CLINIC: travel(Recovery.CLINIC)
	if not s.has_story("appointment"): await appointment()
	await read_scene("I01")
	check(("I01-A" if ordered or visit else "I01-B") in seen, "correct meeting branch")
	check(s.has_story("meeting") and s.has_story("done/I01") and not Recovery.locate(s, Recovery.permit(), true).is_empty(), "meeting gives real certificate")
	check(h.story.get_chat_log("xinru").size()==10 and not h.story.unread_chat("xinru"),"no next-day text before delivery")
	if ordered and not delayed: await contact("xiao_a","I02-1")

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
			motion.global_position = center
			root.push_input(motion, true)
			await process_frame
			var clicks := []
			button.pressed.connect(func(): clicks.append(title))
			for down in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = center
				click.global_position = center
				click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
				click.pressed = down
				root.push_input(click, true)
			await tick()
			check(clicks.size()==1, "one click on " + title)
			print("SERVICE ", title, " clicks=", clicks.size(), " page=",h.screen," node=",h.story.active_id," available=",h.story.available()," check=",s.content_flags.get(Recovery.CHECK,""))
			return
	check(false, "missing " + title)

func reload_save(write := true) -> void:
	check(h.save_path.begins_with("user://content_preview/"), "isolated saves")
	if write: check(s.save_current(h.save_path) == OK, "write checkpoint")
	var clone = h.State.new()
	if not clone.load_cabin(h.save_path,h.Rail.STATIONS.keys()):
		check(false,"load real save")
		return
	h.state = clone
	s = clone
	h.story.bind_state()
	h._bind_quests()
	h.show_cabin()
	await tick()

func delivery() -> void:
	await read_scene("K02" if ordered and not forget else "K01")
	if not ordered or forget:
		var station := Recovery.CLINIC if same else "江浦路"
		check(Recovery.held_at(s) == station and Recovery.locate(s, Recovery.DRUG).is_empty(), "actual checkpoint")
		check(("K01-B" if forget else "K01-A") in seen and "K01-Held" in seen, "checkpoint branch")
		if not ordered: await meeting()
		else:
			check(not Recovery.claim(s).is_empty() and Recovery.held_at(s)==station, "cannot claim without paper")
			check(s.auto_place({"source":"locker","id":item("locker",Recovery.permit()).id},"bag").is_empty(),"take certificate from locker")
		if s.station != station:
			check(not Recovery.claim(s).is_empty() and Recovery.held_at(s)==station, "cannot claim elsewhere")
			travel(station)
		if same:
			await cabin_button("凭证领取暂存药品")
		else:
			h.use_hotspot("trade")
			await photo("claim")
			await press_service("凭证领取暂存药品")
		await read_scene("K03")
	check(Recovery.released(s) and Recovery.locate(s, Recovery.permit()).is_empty(), "one cleared box, certificate consumed")
	if s.station != Recovery.CLINIC: travel(Recovery.CLINIC)
	await read_scene("L01")
	await photo("confirm")
	choose("取消")
	await tick()
	check(Recovery.can_deliver(s) and h.story.active_id.is_empty(), "cancelling delivery preserves box")
	if ordered:
		h.use_hotspot("trade")
		await press_service("交给医生 · 氯巴占片")
	else: await cabin_button("交付氯巴占片")
	await read_scene("L01")
	var before: float = s.account
	choose("确认交付")
	check(Recovery.reward_pending(s) and s.content_flags[Recovery.DAY] == s.day and Recovery.locate(s, Recovery.DRUG).is_empty() and s.account == before, "delivery once and leave reward pending")
	if delayed:
		# A second-milestone save has the real receipt but no ongoing L01 dialogue.
		h.story.cancel()
		await reload_save()
	await read_scene("L01-Doctor")
	if delayed or late:
		choose("稍后领取")
		await reload_save()
		if late: return
		await cabin_button("领取邮件收发模块")
	else: choose("领取邮件收发模块")
	await read_scene("L01-Reward")
	check(not Recovery.reward_pending(s) and s.has_story(Recovery.REWARD) and not Recovery.receive_module(s) and not s.has_story(Recovery.INSTALLED), "unique reward")
	check(not h.story.unread_chat("xinru") and h.story.get_chat_log("xinru").size()==10,"day of delivery")
	print("HOSPITAL ROUTE ", "ordered" if ordered else "early", " day=", s.day)

func install() -> void:
	await cabin_button("安装邮件收发模块")
	await read_scene("MailInstall")
	choose("安装")
	await read_scene("MailBound")
	check(s.has_story(Recovery.INSTALLED) and not Recovery.install_module(s) and h.story.ui.ending == null, "only first install")

func cabin_idle(label: String) -> void:
	for frame in 12:
		await process_frame
		if not h.story.active_id.is_empty(): break
	check(h.screen=="cabin" and h.story.active_id.is_empty() and not h.story.ui.blocking and h.story.ui.ending==null and h.view.can_process(), "free cabin " + label)

func mail_task(title: String, done := false) -> void:
	var rows := Quests.get_visible_quests(s).filter(func(q): return q.id == "m_mail_finale")
	if title.is_empty():
		check(rows.is_empty(), "no unavailable mail task")
	else:
		check(rows.size()==1 and rows[0].title==title and rows[0].done==done, "single task " + title)
	var toast = h.quest_toast
	for notice in toast.pending + [toast.current]:
		if not notice.is_empty() and notice.task.id == "m_mail_finale":
			check(notice.task.title==title and notice.completed==done, "notification matches action")

func cabin_walk(distance: float) -> void:
	var player = h.story.player
	var dest: float = h.story.spot.position.x - distance
	for frame in 40:
		var diff: float = dest - player.position.x
		if absf(diff)<1: break
		player.walk(signf(diff),minf(0.05,absf(diff)/player.walk_speed))
		await process_frame
	player.walk(0.0,0.01)
	await tick()
	check(absf(player.position.x-dest)<1, "walk to distance %s" % distance)

func try_idle_chat() -> void:
	await cabin_walk(355)
	var chat := int(s.story.get("chat",0))
	key(KEY_E)
	check(h.story.active_id=="E0%d" % (chat+1), "normal chat cycle")
	key(KEY_ESCAPE)
	await tick()
	check(h.story.active_id.is_empty() and int(s.story.get("chat",0))==chat,"cancel idle chat")

func recruit_later() -> void:
	travel("同济大学")
	h.use_hotspot("gear")
	h.confirm_departure()
	await tick()
	var surface = h.surface_block
	var street = surface.current_street
	var garage = street.get_node("Middle/地库")
	var child = garage.get_node("Middle/钼钼")
	surface.player_x = street.get_node("Middle/地库入口").position.x
	key(KEY_E)
	await tick()
	surface.player_x = street.to_local(child.global_position).x + 78
	surface.update_interaction_visuals()
	key(KEY_E)
	await read_scene("D02")
	choose("Hello?")
	await read_scene("D03")
	choose("直接换上")
	await read_scene("D05")
	if h.story.active_id == "D06":
		choose("暂时留着")
		await read_scene("D08")
	check(s.has_story("companion") and not s.has_story("resident"),"late garage meeting")
	surface.player_x = street.to_local(garage.get_node("Middle/地库出口").global_position).x
	key(KEY_E)
	h.extract_from_block(s.station)
	await read_scene("D11")
	h.story.submit("小满")
	await read_scene("D13")
	h.story.submit("阿锈")
	await read_scene("D14")
	await cabin_idle("after naming")
	check(s.has_story("resident") and h.story.spot.visible, "real move-in unlocks the conversation")

func finale() -> void:
	if early_install: await install()
	await reload_save()
	check(s.has_story(Recovery.INSTALLED)==early_install, "installation persisted")
	var day: int = s.day
	h.sleep_and_save()
	await reload_save(false)
	check(s.day == day+1 and h.story.unread_chat("xinru") and h.story.get_chat_log("xinru").size()==10, "unread after rest")
	if delayed:
		h.sleep_and_save()
		await reload_save(false)
		check(s.day == day+2 and h.story.unread_chat("xinru"), "unread for another day")
	mail_task("")
	if not ordered: travel("江浦路")
	if early_install and ordered: await try_idle_chat()
	await contact("xinru","L02")
	check(h.story.get_chat_log("xinru").size()==18, "original history and complete follow-up coexist")
	check(Quests.get_visible_quests(s).any(func(q):return q.id == "m_fushun_revisit" and not q.done),"return task")
	if not ordered:
		await contact("xiao_a","I02-1")
		travel(Recovery.CLINIC)
	await read_scene("L03")
	for i in 3: key(KEY_SPACE)
	await cabin_idle("after L03")
	check(Quests.get_visible_quests(s).any(func(q):return q.id == "m_fushun_revisit" and q.done),"return task complete")
	check(not seen.has("M01") and not s.has_story("done/M01"),"L03 does not chain the finale")
	for entry in h.quest_toast.pending + [h.quest_toast.current]:
		if not entry.is_empty() and entry.task.id=="m_fushun_revisit":
			check(entry.completed, "no stale visit request after L03")
	await photo("L03-free")
	if late:
		check(Recovery.reward_pending(s) and not s.has_story(Recovery.INSTALLED), "revisit is independent of delayed reward")
		mail_task("领取邮件收发模块")
		await reload_save()
		await cabin_idle("delayed reward")
		await cabin_button("领取邮件收发模块")
		await read_scene("L01-Reward")
		await cabin_idle("after collecting")
	if not early_install:
		mail_task("安装邮件收发模块")
		if not no_child: await try_idle_chat()
		await cabin_button("安装邮件收发模块")
		await read_scene("MailInstall")
		choose("稍后安装")
		await reload_save()
		await cabin_idle("deferred installation")
		mail_task("安装邮件收发模块")
		await install()
		await cabin_idle("after MailBound")
	if no_child:
		check(not seen.has("M01") and h.story.active_id.is_empty() and not seen.has("J01") and not seen.has("J04") and not str(seen).contains("-Talk"), "no premature Momo")
		check(not h.story.spot.visible and not h.story.spot.get_node("Prompt").visible,"empty seat has no marker")
		mail_task("")
		await recruit_later()
		# The extra detour to Tongji can exhaust the initial train charge.
		var shortfall: float = s.route_shortfall("江浦路")
		if shortfall > 0: check(s.buy_emergency_power(shortfall) == shortfall, "pay for the return trip")
	mail_task("和钼钼聊聊")
	if not ordered or delayed:
		travel("江浦路")
		await cabin_idle("other station")
		await reload_save()
		await cabin_idle("reload awaiting talk")
		mail_task("和钼钼聊聊")
	var d = h.story
	var chat := int(s.story.get("chat",0))
	var near_first := early_install and ordered
	if not near_first:
		await cabin_walk(620)
		var far = d.spot.get_node("Prompt")
		check(not d.spot.nearby and far.is_visible_in_tree() and far.text=="！", "story marker at distance")
		key(KEY_E)
		await cabin_idle("remote E")
		await photo("M01-marker")
		await cabin_walk(355)
	await cabin_idle("proximity alone")
	var prompt = d.spot.get_node("Prompt")
	check(d.spot.nearby and prompt.is_visible_in_tree() and prompt.text.begins_with("E") and prompt.text.contains(str(s.story.get("钼钼","钼钼"))),"near prompt and nickname")
	h.use_hotspot("bag")
	await tick()
	check(is_instance_valid(h.active_overlay_ui) and not prompt.is_visible_in_tree() and not d.spot.get_node("Glow").visible,"bag covers prompt")
	key(KEY_E)
	check(d.active_id.is_empty(),"no E through bag")
	key(KEY_ESCAPE)
	await cabin_idle("bag closed")
	if not near_first:
		h.use_hotspot("trade")
		await tick()
		h.show_cabin()
		await cabin_idle("return from trade")
	var held := InputEventKey.new()
	held.keycode = KEY_E
	held.physical_keycode = KEY_E
	held.pressed = true
	held.echo = true
	root.push_input(held,true)
	await cabin_idle("held E")
	check(d.spot.nearby and d.spot.get_node("Prompt").is_visible_in_tree(), "prompt restored")
	await photo("M01-near")
	var items: Array = s.inventory.duplicate(true)
	var at_day: int = s.day
	var sounds := []
	var audio = root.get_node("AudioManager")
	audio.triggered.connect(func(id): sounds.append(id))
	key(KEY_E)
	check(d.active_id=="M01" and d.current().lines[0].text=="阿锈。" and int(s.story.line)==0, "fresh E starts first line, no input leak")
	check(not d.spot.get_node("Prompt").is_visible_in_tree(), "story hides prompt")
	await read_scene("M01")
	var ui = h.story.ui
	if not ui.ending:
		check(false,"missing ending")
		return
	check(not d.spot.get_node("Prompt").is_visible_in_tree() and not d.spot.get_node("Glow").visible, "no prompt during credits")
	mail_task("和钼钼聊聊",true)
	var mail = ui.ending.get_child(0)
	var card = ui.ending.get_child(1)
	check(not mail.visible and not card.visible and ui.blocking, "silent pause")
	key(KEY_SPACE)
	await create_timer(1.6).timeout
	check(mail.visible and not card.visible and mail.text=="您有一封新邮件。", "notification")
	await photo("mail")
	await create_timer(3.4).timeout
	await photo("ending")
	if audio._enabled:
		check(sounds.count("pc_message_select") == 1, "one actual mail sound")
		print("MAIL SOUND ", sounds.count("pc_message_select"))
	check(card.visible and s.has_story("done/M01") and s.day==at_day and s.inventory==items, "credits without reset")
	var buttons = card.get_child(-1)
	buttons.get_child(1).pressed.emit()
	var dialog = h.get_node("ReturnConfirmation")
	check(dialog.dialog_text.contains("床铺"), "menu warns about unsaved progress")
	if menu:
		dialog.confirmed.emit()
		await tick()
		check(current_scene != null and current_scene.scene_file_path.ends_with("main_menu.tscn"), "safe menu exit")
		return
	dialog.canceled.emit()
	await tick()
	buttons.get_child(0).pressed.emit()
	await tick()
	check(h.screen=="cabin" and not ui.blocking and not h.story_settings_hidden and h.view.process_mode!=Node.PROCESS_MODE_DISABLED and s.day==at_day and s.inventory==items, "resume cabin")
	check(int(s.story.get("chat",0))==chat and seen.count("M01")==1, "ending preserves daily chat")
	await cabin_walk(600)
	check(not d.spot.get_node("Prompt").visible, "marker cleared")
	await cabin_walk(355)
	key(KEY_E)
	await read_scene("E0%d" % (chat+1))
	check(int(s.story.chat)==(chat+1)%3,"daily chat advances after credits")
	await reload_save()
	check(h.story.active_id.is_empty() and ui.ending==null and s.has_story("done/M01"),"no replay on reload")
	mail_task("和钼钼聊聊",true)
	if s.station!="江浦路": travel("江浦路")
	await tick()
	check(stock()==4, "daily refill")
	h.use_hotspot("trade")
	h.view.queue_buy("suit_cell")
	h.view.execute_trade()
	for frame in 300:
		await process_frame
		if not h.view._animating: break
	check(stock()==3, "post-ending trade")
	h.show_cabin()
	h.use_hotspot("gear")
	h.choose_gear("heavy",true)
	h.confirm_departure()
	await tick()
	check(s.trip_active and h.screen=="surface", "post-ending exploration")
	h.return_to_cabin()
	await tick()
	check(h.screen=="cabin" and not s.trip_active and ui.ending==null and h.story.active_id.is_empty(), "return after ending")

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
	h.story.start()
	if not no_child: s.mark_story("resident")
	for id in ["E04","F01"]: s.mark_story("done/"+id)
	if ordered:
		await meeting()
		travel("江浦路")
		await read_scene("I03")
		if forget:
			var ticket := Recovery.locate(s,Recovery.permit(),true)
			check(s.auto_place({"source":ticket.container,"id":ticket.entry.id},"locker").is_empty(), "leave paper in locker")
			h.use_hotspot("gear")
			h.choose_gear("heavy",true)
			var account: float = s.account
			h.confirm_departure()
			await read_scene("I03-Permit")
			await photo("warning")
			choose("返回整备")
			check(not s.trip_active and s.account==account, "permit warning cancel")
			h.confirm_departure()
			await read_scene("I03-Permit")
			choose("继续出发")
			await read_scene("I03-Cell")
			choose("返回整备")
			check(not s.trip_active and s.account==account, "cell warning cancel")
			h.show_cabin()
	check(District.issues().is_empty() and District.station_scenes().size() == 8 and District.editor_scenes().size() == 12, "catalog")
	await shopping()
	if same:
		s.mark_story("pickup_unlocked")
		await appointment()
	check(s.place({"source":"locker","id":item("locker","flashlight").id,"rotated":false}, "pocket", Vector2i.ZERO) and s.replace_battery().is_empty(), "install light and battery")
	check(s.add_supply("wrench", "locker"), "stock a wrench for the hospital route")
	check(s.auto_place({"source":"locker","id":item("locker","wrench").id}, "bag").is_empty() and s.equip_wrench().is_empty(), "wrench")
	h.story.start()
	h.use_hotspot("gear")
	h.choose_gear("heavy", true)
	start_ms = Time.get_ticks_msec()
	h.confirm_departure()
	if forget:
		await read_scene("I03-Permit")
		choose("继续出发")
	if h.story.active_id == "I03-Cell":
		await read_scene("I03-Cell")
		choose("继续出发")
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
	await read_scene("" if no_child else "J01")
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
	await investigate(854,"J02")
	await investigate(1519,"J02-Plan")
	if not real_time:
		g.move_horizontal(1, 16)
		check(absf(g.player_x-2172) < 1, "west blocked")
	await walk(1630)
	await photo("03_detour")
	await cross_link(1950,"west",WAITING,380)
	await investigate(1047,"J03")
	if deep:
		await walk(1030)
		await photo("extra_waiting")
		await walk(1981)
		check(g.interaction().piece.item_kind == "copper", "optional recovery")
		key(KEY_E)
	await cross_link(1750,"corridor",BRIDGE,380)
	await walk(986)
	await read_scene("" if no_child else "J04")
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
	var stop := "抚顺路" if same else "江浦路"
	if same:
		await walk(180)
		key(KEY_E)
		check(g.current_street.identity() == "street_fushun_road", "walk back to clinic before meeting")
	await walk(535)
	check(g.interaction().piece.station_name == stop and s.remaining_ms() > 0, "return to station")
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
	await process_frame
	check(not s.trip_active and h.screen == "cabin" and s.station == stop and s.account == at_start+200, "extract with deposit")
	check(s.market_offer("stock","suit_cell","江浦路").remaining==0, "no restock after trip")
	await photo("cleared" if ordered else "held")
	if visit:
		await tick()
		check(Recovery.record(s).is_empty() and h.story.active_id.is_empty(), "visiting without medicine bypasses inspection")
		await meeting()
		travel("江浦路")
		await read_scene("I03")
	else:
		await delivery()
		await finale()
	print("FLOW ", seen)
	if is_instance_valid(h): h.queue_free()
	await process_frame
	if not shots.is_empty():
		root.get_node("AudioManager").zone("")
		await create_timer(1.5).timeout
	print("XINHUA: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
