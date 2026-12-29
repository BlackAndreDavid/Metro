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

func walk_to(node: String) -> void:
	var building = surface.current_street.get_node("Middle/建筑1")
	if node == "百元纸币" and not surface.inside:
		surface.place_player(building.area_bounds(surface.current_street, "Interaction/Shape").get_center().x)
		surface.interact()
		check(surface.inside == building, "enter shop for the banknote")
	elif node != "百元纸币" and surface.inside:
		var door = building.get_node("Interior/出口")
		surface.place_player(door.area_bounds(surface.current_street, "Interaction/Shape").get_center().x)
		surface.interact()
		check(not surface.inside, "leave shop for street events")
	var item = building.get_node("Interior/百元纸币") if node == "百元纸币" else surface.current_street.get_node("Middle/" + node)
	surface.place_player(surface.current_street.to_local(item.global_position).x)
	surface.update_interaction_visuals()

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

func check_outing() -> void:
	state.station = "同济大学"
	state.account = 1000
	state.mark_story("independent")
	state.mark_story("done/D01")
	story.start()
	await depart()
	for node in ["中国地图", "废墟"]:
		walk_to(node)
		check(surface.interaction().is_empty(), "hidden before resident " + node)
	check(story.choose_event("pickup/banknote").is_empty(), "banknote story requires resident")
	state.end_trip()
	home.show_cabin()
	await tick()
	state.mark_story("resident")
	await depart()
	if DisplayServer.get_name() != "headless":
		for i in 18: await process_frame
	walk_to("百元纸币")
	check(home.surface_prompt.text.contains("百元纸币"), "actual pickup prompt")
	var old_bag = state.inventory.duplicate(true)
	var old_pocket = state.pocket.duplicate(true)
	for target in ["bag", "pocket"]:
		for n in 50:
			if not state.add_supply("aaa", target): break
	press(KEY_E)
	await tick()
	check(story.active_id=="PackFull" and state.supply_count("banknote") == 0 and not state.has_story("done/F03"), "full bag hint does not consume the banknote or start its story")
	await finish_call("PackFull")
	press(KEY_E)
	await tick()
	check(story.active_id.is_empty(), "pack hint only plays once")
	state.inventory.assign(old_bag)
	state.pocket.assign(old_pocket)
	press(KEY_E)
	await tick()
	check(state.supply_count("banknote") == 1 and story.active_id == "F03", "banknote in inventory")
	var note = state.ITEM_DEFINITIONS["banknote"]
	check(note.texture_path.ends_with("/百元纸币.png") and note.texture.get_size() == Vector2(273, 273)
		and note.footprint() == Vector2i.ONE and note.cell_offsets().size() == 1, "pink banknote uses one original art cell")
	if story.active_id == "F03":
		story.ui._finish_text()
		await capture("news-banknote")
	walk_to("中国地图")
	check(home.surface_prompt.text.contains("查看中国地图"), "wall map prompt")
	press(KEY_E)
	press(KEY_E)
	await tick()
	check(story.active_id == "F03" and story.pending.count("wall_map") == 1, "queue once during previous call")
	await finish_call("F03")
	if story.active_id == "F04":
		story.ui._finish_text()
		await capture("news-wall-map")
	press(KEY_E)
	await finish_call("F04")
	check(surface.interaction().is_empty() and home.surface_prompt.text.is_empty(), "spent map has no stale prompt")
	walk_to("废墟")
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
	story.elapsed = 10.0
	await tick()
	await finish_call("F01")
	state.end_trip()
	home.show_cabin()
	await tick()
	var clone = home.State.new()
	check(clone.load_data(JSON.parse_string(JSON.stringify(state.save_data())), home.Rail.STATIONS.keys()) and clone.supply_count("banknote") == 1 and clone.has_story("done/F05"), "save item and progress")
	await depart()
	for node in ["百元纸币", "中国地图", "废墟"]:
		walk_to(node)
		press(KEY_E)
		await tick()
		check(surface.interaction().is_empty() and story.active_id.is_empty(), "once only " + node)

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
