extends SceneTree

var checks := 0
var failures := 0
var home
var state
var story
var surface

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label + " / " + story.active_id)

func tick() -> void:
	await process_frame
	await process_frame

func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)

func capture(name: String) -> void:
	var folder := OS.get_environment("METRO_CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name() == "headless": return
	if name in ["tongji-old", "fudan-room", "fudan-map"]:
		await create_timer(0.8).timeout
	if name in ["news-card", "news-tasks"]:
		for i in 18: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))

func check_news() -> void:
	var seen := {}
	for day in range(1, 31):
		state.day = day
		var lines: PackedStringArray = state.news().split("\n")
		if day <= 3:
			check(lines.size() == 4 and lines[-1] == state.MAIL_BULLETIN and lines[-2] == state.REPAIR_BULLETIN, "pinned mail ends every loop")
		else:
			check(lines.size() == 3 and not state.news().contains(state.MAIL_BULLETIN) and lines[-1] == state.REPAIR_BULLETIN, "mail expired, repairs retained")
		var event: Dictionary = state.market_event()
		seen[event.kind] = true
		check(lines[0].contains(state.item_name(event.kind)) and is_equal_approx(state.market_multiplier(event.kind), 1.0 + event.percent / 100.0), "price announcement")
		if state.is_blackout():
			check(lines[1].contains("今日全线停电") and state.charger_stock("四平路") == 0.0, "closed chargers")
		elif state.is_blackout(1):
			check(lines[1].contains("明日计划停电"), "blackout warning")
		else:
			var station: String = state.news_charger()
			var supply := int(state.charger_stock(station))
			check(state.Markets.STATION_OVERRIDES.has(station) and lines[1].begins_with(station) and not lines[1].contains("站站") and lines[1].contains("无可用" if supply == 0 else "%d 度" % supply), "station quota")
	check(seen.size() >= 3, "daily variety")
	# Both sides of the same market must reflect the exact advertised percentage.
	var regular_prices := {}
	var special_prices := {}
	for day in range(1, 61):
		state.day = day
		var quotes := [state.market_offer("stock", "copper", "同济大学").price, state.market_offer("demand", "copper", "同济大学").price]
		if state.market_event().kind == "copper":
			special_prices[day] = quotes
		else:
			regular_prices[day] = quotes
	check(not special_prices.is_empty() and not regular_prices.is_empty(), "copper has ordinary and shortage days")
	if not special_prices.is_empty() and not regular_prices.is_empty():
		for side in 2:
			check(is_equal_approx(special_prices.values()[0][side], snappedf(regular_prices.values()[0][side] * 1.10, 0.1)), "10% price on both sides")
	state.day = 2
	var clone = home.State.new()
	var data = JSON.parse_string(JSON.stringify(state.save_data()))
	check(clone.load_data(data, home.Rail.STATIONS.keys()) and clone.news() == state.news(), "same news after loading")
	state.day = 1
	var cabin = home.view.get_node("CabinArtwork")
	cabin.refresh_dynamic()
	var ticker: String = cabin._news_label.text
	check(ticker.strip_edges().ends_with(state.MAIL_BULLETIN) and ticker.count(state.MAIL_BULLETIN) == 1, "cabin marquee has one mail item at the end")
	var prefix := ticker.left(ticker.find(state.MAIL_BULLETIN))
	cabin._news_offset = cabin._left_clip.size.x + cabin._f_led_side_48.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	cabin._process(0.0)
	await tick()
	await capture("news-mail")
	var offset: float = cabin._news_offset
	home.show_computer()
	home.show_cabin()
	cabin = home.view.get_node("CabinArtwork")
	check(is_equal_approx(cabin._news_offset, offset), "opening computer does not reset the ticker")
	cabin._news_offset = cabin._news_label.size.x + cabin._left_clip.size.x
	cabin._process(0.05)
	check(cabin._news_label.position.x >= cabin._left_clip.size.x - 5.0, "marquee starts next loop")
	state.day = 4
	cabin.refresh_dynamic()
	check(not cabin._news_label.text.contains(state.MAIL_BULLETIN), "day four marquee")
	state.day = 1
	cabin.refresh_dynamic()
	home.show_news()
	await tick()
	var card = home.map_scene.view.get_node("NewsCard")
	var body: Label = card.get_node("NewsBody")
	check(body.text == "\n\n".join(state.news().split("\n")), "separate bulletins by one blank line in the news card only")
	check(body.position.y + body.get_minimum_size().y < 427, "all lines fit above news close button")
	await capture("news-card")
	home.map_scene.exit()
	await tick()

func walk_x(x: float) -> void:
	for step in 400:
		var diff: float = x - surface.player_x
		if absf(diff) < 1.0: break
		var before: float = surface.player_x
		surface.move_horizontal(signf(diff), minf(0.08, absf(diff) / surface.world_hero.walk_speed))
		if is_equal_approx(surface.player_x, before): break
	surface.move_horizontal(0.0, 0.01)
	surface.refresh_scene()
	surface.update_interaction_visuals()
	check(absf(surface.player_x - x) < 1.0, "reachable %.1f, stopped at %.1f" % [x, surface.player_x])

func walk_piece(piece: Node2D) -> void:
	walk_x(surface.current_street.to_local(piece.global_position).x)

func trace_note(source: String) -> void:
	print("BANK ", source, " ", state.station, "/", surface.inside.label_text() if is_instance_valid(surface.inside) else home.screen,
		" x=", surface.player_x, " companion=", state.has_story("companion"), " resident=", state.has_story("resident"),
		" active=", story.active_id, " pending=", story.pending,
		" zones=", story.queued_zones.keys(), " done/F03=", state.has_story("done/F03"), " count=", state.supply_count("banknote"))

func record_pickup(event: String) -> void:
	if event == "pickup/banknote":
		trace_note(event)
		check(story.trip.get("pickup", false), "ordinary pickup progress preserved")
		if not state.has_story("resident") or state.has_story("done/F03"):
			check_no_f03("during pickup notification")

func read_until_choice() -> void:
	for i in 120:
		if story.active_id.is_empty() or story.ui.controls.visible: return
		story.advance()
	check(false, "stuck while reading")

func invite_in_garage() -> void:
	var street = surface.current_street
	walk_piece(street.get_node("Middle/地库入口"))
	press(KEY_E)
	await tick()
	var garage = street.get_node("Middle/地库")
	check(surface.active_garage == garage, "garage entered")
	var child = garage.get_node("Middle/钼钼")
	walk_x(street.to_local(child.global_position).x + 78)
	press(KEY_E)
	await tick()
	check(story.active_id == "D02", "first encounter")
	read_until_choice()
	story.select(0)
	read_until_choice()
	check(story.active_id == "D04", "gift")
	story.select(0)
	read_until_choice()
	if story.active_id == "D06":
		story.select(1)
		read_until_choice()
	await tick()
	check(state.has_story("companion") and not state.has_story("resident") and story.active_id.is_empty(), "invited but not resident")
	walk_piece(garage.get_node("Middle/地库出口"))
	press(KEY_E)
	await tick()
	check(surface.active_garage == null and state.trip_active, "same outing after D08")

func set_case(fresh) -> void:
	state = fresh
	home.state = state
	story.bind_state()
	home._bind_quests()
	state.story_event.connect(record_pickup)
	home.show_cabin()
	await tick()

func fresh_case(station: String) -> void:
	var fresh = home.State.new()
	fresh.station = station
	fresh.account = 2000
	fresh.world_seed = 1205
	fresh.mark_story("independent")
	await set_case(fresh)
	story.start()

func reload_case() -> void:
	var saved = home.State.new()
	check(home.save_path.begins_with("user://content_preview/"), "isolated test slot")
	if not home.save_path.begins_with("user://content_preview/"): return
	check(state.save_current(home.save_path) == OK and saved.load_cabin(home.save_path, home.Rail.STATIONS.keys()), "save and reload")
	await set_case(saved)

func leave_building() -> void:
	walk_piece(surface.inside.get_node("Interior/出口"))
	press(KEY_E)
	await tick()
	check(surface.inside == null, "leave through exit")

func enter_building(building: Node2D) -> void:
	walk_piece(building)
	press(KEY_E)
	await tick()
	check(surface.inside == building, "use building door")

func visit_note() -> int:
	var building = surface.current_street.get_node("Middle/建筑1")
	await enter_building(building)
	check(not building.has_node("Interior/中国地图"), "no wall map in shared teaching room")
	var piece = building.get_node("Interior/百元纸币")
	walk_piece(piece)
	return surface.loot_slots[piece]

func check_no_f03(label: String) -> void:
	check(story.active_id != "F03" and not story.pending.any(func(t): return t in ["money", "pickup/money", "pickup/banknote"])
		and not story.queued_zones.values().any(func(r): return r.id == "F03"), "no banknote call or queue " + label)

func pickup_early() -> void:
	var slot: int = await visit_note()
	check(state.ground_kind(slot) == "banknote" and story.choose_event("pickup/banknote").is_empty(), "present even if ineligible")
	trace_note("before-E")
	press(KEY_E)
	check_no_f03("after E")
	await tick()
	trace_note("after-dispatch")
	check(state.inventory.any(func(it): return it.kind == "banknote") and state.supply_count("banknote") == 1, "note in bag before move-in")
	check_no_f03("after dispatch")
	check(not state.has_story("done/F03"), "pickup leaves the future call available")
	await leave_building()

func check_move_in(rescue: bool) -> void:
	await fresh_case("同济大学")
	await reload_case()
	await depart()
	if story.active_id == "D01": read_until_choice()
	await invite_in_garage()
	await pickup_early()
	if rescue:
		state.trip_deadline_ms = Time.get_ticks_msec() - 1
		check(home.check_trip_timeout(), "timeout outside")
	else:
		walk_piece(surface.station_nodes[state.station])
		press(KEY_E)
		home.view.get_node("ConfirmExtractOverlay/ViewportContainer/Viewport/Root3840/Modal/OkBtn").pressed.emit()
	await tick()
	check(story.active_id == ("D10" if rescue else "D11"), "rescue or extraction after invitation")
	read_until_choice()
	story.submit("小满")
	read_until_choice()
	story.submit("青梨")
	read_until_choice()
	await tick()
	check(state.has_story("resident") and not state.has_story("companion") and story.resolve("{钼钼}和{阿锈}") == "小满和青梨", "D14 move-in")
	check_no_f03("after D14")
	check(not state.has_story("done/F03"), "early pickup not replayed at home")
	print("BANK D14 rescue=", rescue, " resident=", state.has_story("resident"), " companion=", state.has_story("companion"),
		" active=", story.active_id, " pending=", story.pending, " done/F03=", state.has_story("done/F03"))
	if not rescue:
		await reload_case()
		check(state.supply_count("banknote") == 1 and state.sort_container("bag").is_empty(), "sort bag with old note after reload")
		var old = state.inventory.filter(func(it): return it.kind == "banknote").front()
		check(state.auto_place({"source":"bag", "id":old.id}, "locker").is_empty(), "store old note")
		check(state.auto_place({"source":"locker", "id":old.id}, "bag").is_empty(), "withdraw old note")
		check_no_f03("sorting and transferring old note")
	state.next_day()
	await depart()
	check_no_f03("next outing")
	check(not state.has_story("done/F03") and story.choose_event("money").get("id") == "F03", "eligible after move-in")

func depart() -> void:
	home.loadout = {"light": false, "heavy": true, "wrench": false, "crowbar": false}
	home.confirm_departure()
	await tick()
	surface = home.surface_block

func finish_call(id: String) -> void:
	check(story.active_id == id and story.ui.style == "radio" and not story.ui.blocking, id + " non-blocking call")
	var lines = story.book.nodes[id].lines
	for i in lines.size():
		if story.active_id != id: break
		check(story.ui.words.text == story.resolve(lines[i].text), id + " line " + str(i))
		story.advance()
	await tick()
	check(state.has_story("done/" + id), id + " complete")

func check_pickup(rescue: bool) -> void:
	await check_move_in(rescue)
	if not rescue: await check_old_site()
	var slot: int = await visit_note()
	check(home.surface_prompt.text.contains("百元纸币"), "actual pickup prompt")
	var count: int = state.supply_count("banknote")
	if rescue:
		# After rescue there is no backpack. Quick pickup can still use the pocket.
		press(KEY_E)
	else:
		await check_full_bag(count)
		home.select_cargo("ground", slot)
		check(not home.selection.is_empty(), "select note")
		home.clear_selection()
		check_no_f03("cancel")
		home.select_cargo("ground", slot)
		home.move_cargo("bag", Vector2i(-1, -1))
		check_no_f03("failed placement")
		check(state.ground_kind(slot) == "banknote" and not state.has_story("done/F03"), "cancel or bad cell leaves loot and story")
		var space = state.first_free_placement("banknote", "bag")
		home.move_cargo("bag", space.cell)
	check(story.pending.count("pickup/banknote") == 1, "queue one fresh pickup")
	await tick()
	trace_note("call-start")
	check(state.supply_count("banknote") == count + 1 and story.active_id == "F03", "new note triggers F03")
	var note = state.ITEM_DEFINITIONS["banknote"]
	check(note.texture_path.ends_with("/百元纸币.png") and note.texture.get_size() == Vector2(273, 273)
		and note.footprint() == Vector2i.ONE and note.cell_offsets().size() == 1, "pink banknote uses one original art cell")
	if story.active_id == "F03":
		story.ui._finish_text()
		await capture("news-banknote")
	await finish_call("F03")
	await leave_building()
	if rescue:
		home.extract_from_block(state.station)
		await tick()
		return
	await check_ruins()
	home.extract_from_block(state.station)
	await tick()
	await depart()
	var spent: int = await visit_note()
	press(KEY_E)
	await tick()
	check(state.ground_kind(spent).is_empty() and surface.interaction().is_empty() and story.active_id.is_empty(), "same day no second banknote")
	await leave_building()
	walk_piece(surface.current_street.get_node("Middle/废墟"))
	press(KEY_E)
	await tick()
	check(surface.interaction().is_empty() and story.active_id.is_empty(), "once only ruins")
	home.extract_from_block(state.station)
	await tick()
	await reload_case()
	check(state.supply_count("banknote") == count + 1 and state.has_story("done/F05") and state.has_story("done/F03"), "save item and progress")
	state.next_day()
	await depart()
	await visit_note()
	press(KEY_E)
	await tick()
	check(state.supply_count("banknote") == count + 2 and state.has_story("done/F03"), "another pickup after reload")
	check_no_f03("spent call")
	home.extract_from_block(state.station)
	await tick()

func check_full_bag(count: int) -> void:
	var old_bag = state.inventory.duplicate(true)
	var old_pocket = state.pocket.duplicate(true)
	for target in ["bag", "pocket"]:
		for n in 50:
			if not state.add_supply("aaa", target): break
	press(KEY_E)
	check_no_f03("full bag")
	await tick()
	check(story.active_id == "PackFull" and state.supply_count("banknote") == count and not state.has_story("done/F03"), "full bag does not consume the banknote or start its story")
	await finish_call("PackFull")
	press(KEY_E)
	await tick()
	check(story.active_id.is_empty(), "pack hint only plays once")
	state.inventory.assign(old_bag)
	state.pocket.assign(old_pocket)

func check_old_site() -> void:
	walk_x(2280)
	await tick()
	check(not surface.current_street.has_node("Middle/中国地图") and surface.interaction().is_empty() and home.surface_prompt.text.is_empty(), "no old Tongji map or prompt")
	press(KEY_E)
	await tick()
	check(story.active_id.is_empty() and "wall_map" not in story.pending and not state.has_story("done/F04"), "nothing at former map")
	await capture("tongji-old")

func check_ruins() -> void:
	walk_piece(surface.current_street.get_node("Middle/废墟"))
	check(home.surface_prompt.text.contains("查看废墟") and story.active_id.is_empty(), "ruins wait for E")
	press(KEY_B)
	await tick()
	press(KEY_E)
	await tick()
	check(story.active_id.is_empty(), "opening bag blocks story key")
	press(KEY_B)
	await tick()
	press(KEY_E)
	await tick()
	if story.active_id == "F05":
		story.ui._finish_text()
		await capture("news-ruins")
	await finish_call("F05")

func visit_map(eligible: bool) -> Node2D:
	await depart()
	if story.active_id == "D01": read_until_choice()
	var building = surface.current_street.get_node("Middle/建筑1")
	var marker = building.get_node("Interior/中国地图")
	var art: Sprite2D = marker.get_node("墙贴")
	var zones := get_nodes_in_group("metro_story_zones").filter(func(z): return surface.is_ancestor_of(z) and z.event_name == "wall_map")
	check(zones == [marker] and marker.require_interact and marker.frequency == 0 and marker.presentation == 0, "single Fudan interact zone inherits F04")
	walk_piece(marker)
	check(not art.is_visible_in_tree() and not surface.interaction().has("zone"), "map hidden from exterior")
	press(KEY_E)
	await tick()
	check(not surface.inside and story.active_id.is_empty() and "wall_map" not in story.pending, "no interaction through walls")
	await enter_building(building)
	var pose: Transform2D = surface.current_street.global_transform.affine_inverse() * art.global_transform
	check(art.is_visible_in_tree() and art.texture.resource_path == "res://assets/textures/authored/yangpu/中国地图_教学挂图.png"
		and art.texture.get_size() == Vector2(156, 106) and pose.get_scale().is_equal_approx(Vector2.ONE), "visible at entry, native size including parents")
	if eligible:
		check(surface.interaction().is_empty(), "walk up to the map after entry")
		await capture("fudan-room")
	walk_piece(marker)
	await tick()
	check(story.active_id.is_empty() and "wall_map" not in story.pending, "never auto-start map")
	check((surface.interaction().get("zone") == marker) == eligible and home.surface_prompt.text.contains("查看中国地图") == eligible, "map eligibility at center")
	if not eligible:
		press(KEY_E)
		await tick()
		check(story.active_id.is_empty() and "wall_map" not in story.pending and art.is_visible_in_tree(), "no map call, art stays")
	return marker

func check_fudan() -> void:
	await fresh_case("复旦大学")
	state.mark_story("resident")
	state.mark_story("done/D01")
	state.story["钼钼"] = "小满"
	await reload_case()
	var map = await visit_map(true)
	var center: float = surface.player_x
	walk_x(center + map.radius - 1)
	check(surface.interaction().get("zone") == map, "nearby loot clear of map interaction")
	walk_x(center - map.radius + 1)
	check(home.surface_prompt.text.contains("查看中国地图"), "map prompt")
	await capture("fudan-map")
	var inventory = state.inventory.duplicate(true)
	story.elapsed = 10.0
	await tick()
	press(KEY_E)
	press(KEY_E)
	await tick()
	check(story.active_id == "F01" and story.pending.count("wall_map") == 1, "queue once during previous call")
	await finish_call("F01")
	if story.active_id == "F04":
		story.ui._finish_text()
		await capture("news-wall-map")
	press(KEY_E)
	await finish_call("F04")
	check(surface.interaction().is_empty() and home.surface_prompt.text.is_empty() and "wall_map" not in story.pending, "spent map has no stale prompt or queue")
	check(map.get_node("墙贴").is_visible_in_tree() and state.inventory == inventory, "permanent art, no loot")
	# Seed 1205 includes the optional cell. 饮用水 is the template node for the circuit board here.
	for node in ["饮用水", "可用内存条", "备用电芯"]:
		var item = surface.inside.get_node("Interior/" + node)
		walk_piece(item)
		var before: int = state.supply_count(item.item_kind)
		check(surface.interaction().get("piece") == item, "neighbor prompt " + node)
		press(KEY_E)
		await tick()
		check(state.supply_count(item.item_kind) == before + 1, "neighbor pickup " + node)
	await leave_building()
	home.extract_from_block(state.station)
	await tick()
	await reload_case()
	check(state.has_story("done/F04"), "legacy completion flag persisted")
	await visit_map(false)

func check_outing() -> void:
	await fresh_case("同济大学")
	await reload_case()
	await depart()
	if story.active_id == "D01": read_until_choice()
	walk_piece(surface.current_street.get_node("Middle/废墟"))
	check(surface.interaction().is_empty(), "ruins hidden before move-in")
	await pickup_early()
	story.notify("pickup/aaa")
	for alias in ["money", "pickup/money"]:
		story.notify(alias)
		check_no_f03(alias)
	check("pickup/aaa" in story.pending, "keep unrelated pending events")
	home.extract_from_block(state.station)
	await tick()
	state.station = "复旦大学"
	await visit_map(false)
	check(not state.has_story("done/F04"), "map unspent before move-in")
	await leave_building()
	home.extract_from_block(state.station)
	await tick()
	await check_pickup(true)
	await check_pickup(false)
	await check_fudan()

func check_todos() -> void:
	state.end_trip()
	home.show_computer()
	home.view._toggle_todo()
	await tick()
	await capture("news-tasks")
	check(home.view._todo_items.size() == 4, "four solo tasks")
	for child in home.view._todo_rows_box.get_children():
		if child is Label: check(child.get_rect().end.x <= 698, "todo text clears checkbox")
	state.mark_story("appointment")
	home.view.setup(state)
	check(home.view._todo_items.any(func(t): return t.id == "m_fushun_meet" and t.reward.contains("药品回收凭证") and not t.done), "meeting reward")
	state.mark_story("meeting")
	home.view.setup(state)
	await tick()
	await capture("news-commission")
	check(home.view._todo_items.any(func(t): return t.id == "m_fushun_meet" and t.done)
		and home.view._todo_items.any(func(t): return t.id == "m_hospital_med" and t.title.contains("新华医院")), "medicine errand after meeting")
	for child in home.view._todo_rows_box.get_children():
		if child is Label: check(child.get_rect().end.x <= 698, "commission text clears checkbox")

func run() -> void:
	root.size = Vector2i(1280, 720)
	home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	state = home.state
	story = home.story
	state.world_seed = 1205
	await tick()
	await check_news()
	await check_outing()
	await check_todos()
	home.queue_free()
	await tick()
	print("STORY_NEWS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
