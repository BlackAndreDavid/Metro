extends SceneTree

var checks := 0
var failures := 0
var home
var d
var s

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label + " / active=" + d.active_id + " " + str(s.story))

func tick(count := 2) -> void:
	for i in count: await process_frame

func flush(id: String) -> void:
	for i in 60:
		if d.active_id!=id or not d.ui.panel or d.ui.controls.visible: return
		d.advance()

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event,true)

func run() -> void:
	root.size = Vector2i(1280,720)
	home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen=="rules": home.dismiss_rules()
	s=home.state
	d=home.story
	d.start()
	await tick()
	flush("A01")
	check(s.story.waiting,"stop for terminal")
	var copy=home.State.new()
	check(copy.load_data(JSON.parse_string(JSON.stringify(s.save_data())),home.Rail.STATIONS.keys()),"can load pending guidance")
	home.state=copy
	s=copy
	d.bind_state()
	await tick()
	check(d.active_id=="A01" and not d.ui.panel and d.ui.prompt.visible,"pending restored at same node")
	home.show_computer()
	await tick()
	flush("A02")
	home.show_map()
	await tick()
	check(d.ui.frame.visible,"station highlighted on map")
	check(s.station=="四平路" and home.map_scene.rail_map.current_station==s.station and d.active_id=="A02","start at Siping and wait for the player to inspect it")
	home.map_scene.select_station("同济大学")
	var original_station: String = s.station
	var original_power: float = s.car_power
	home.map_scene.travel()
	check(home.map_scene.active and s.station == original_station and s.car_power == original_power, "intro map only allows inspection")
	home.map_scene.select_station("四平路")
	await tick()
	home.map_scene.exit()
	await tick()
	s.account=1200
	var lamp = s.locker.filter(func(item):return item.kind == "flashlight")[0]
	check(s.place({"source":"locker","id":lamp.id,"rotated":false}, "pocket", Vector2i.ZERO) and s.replace_battery().is_empty(), "equip lamp for the lesson")
	home.use_hotspot("gear")
	home.confirm_departure()
	await tick()
	flush("A08")
	home.surface_block.move_horizontal(1.0,0.12)
	await tick()
	flush("A09")
	check(d.active_id=="A09" and s.story.waiting,"must actually pick up")
	var street=home.surface_block.current_street
	check(street.scene_file_path.ends_with("/street_siping_road.tscn"),"first outing uses the authored Siping street")
	var water=street.get_node("Middle/建筑1/Interior/饮用水")
	var slot=home.surface_block.loot_slots[water]
	check(s.pick_up_ground(slot),"real successful pickup")
	await tick()
	check(d.active_id=="A10" and d.ui.blocking,"pickup triggers guidance")
	flush("A10")
	home.surface_block.player_x=street.get_node("Middle/地库入口").position.x
	key(KEY_E)
	await tick()
	check(d.active_id=="A12" and not s.has_story("explored"),"teaching shelter excluded from tasks")
	check(home.surface_block.active_garage != null and not street.get_node("Middle/地库/Middle/钼钼").visible, "no child during the first outing")
	check(d.ui.words.text == "好黑啊，什么也看不见。", "player reacts to dark garage")
	d.advance()
	check(d.ui.words.text == "你的手电筒呢？", "A asks about the lamp")
	d.advance()
	var bar = home.view.get_node("PsdHudOverlay").root3840.get_node("FlashlightCharge")
	check(not bar.visible and d.ui.prompt.visible and d.ui.prompt.text == "按1开关手电筒", "prompt appears between lines")
	key(KEY_1)
	await tick()
	check(s.flashlight_on and bar.visible and d.active_id == "A12B" and d.ui.words.text.contains("拿回车上充电"), "switching on shows power and continues lesson")
	var title := bar.get_node("Title") as Label
	var timer := bar.get_parent().get_node("TimeLbl") as Label
	check(title.text == "手电电量 100%" and title.is_visible_in_tree(), "full battery readout appears on switch-on")
	check(bar.get_node("TitleBg").texture == bar.get_parent().get_node("TimerBg").texture
		and title.get_theme_font("font") == timer.get_theme_font("font")
		and title.get_theme_font_size("font_size") == timer.get_theme_font_size("font_size"),
		"flashlight readout uses timer frame and typography")
	check(title.get_global_rect().end.y <= bar.get_node("ChargeFill").get_global_rect().position.y
		and title.get_global_rect().position.y >= bar.get_parent().get_node("StaminaFill").get_global_rect().end.y,
		"flashlight readout fits between stamina and charge")
	flush("A12B")
	flush("A13")
	var full: float = bar.get_node("ChargeFill").size.x
	s.tick_flashlight(1.0)
	home.refresh_surface_light()
	check(bar.visible and bar.get_node("ChargeFill").size.x < full, "charge fill follows battery drain")
	check(title.text == "手电电量 %d%%" % s.installed_charge, "readout follows battery drain")
	key(KEY_1)
	check(not bar.visible and not title.is_visible_in_tree(), "switching off hides charge and title")
	key(KEY_1)
	s.installed_charge = 1
	s.tick_flashlight(1.0)
	home.refresh_surface_light()
	check(not s.flashlight_on and not bar.visible, "empty battery hides charge")
	key(KEY_C)
	await tick()
	check(d.active_id=="A14" and not s.has_story("cell") and s.remaining_ms()==s.trip_limit()*1000,"practice battery")
	home.surface_block.player_x=street.to_local(street.get_node("Middle/地库/Middle/地库出口").global_position).x
	key(KEY_E)
	home.extract_from_block(s.station)
	await tick()
	check(d.active_id=="B03","first timely extraction")
	home.show_locker()
	await tick()
	home.close_overlay_ui()
	await tick()
	flush("B03")
	check(d.active_id=="B04","storage closes")
	home.show_trade()
	await tick()
	check(d.active_id=="B07","no copper")
	home.show_cabin()
	home.show_computer()
	home.show_map()
	await tick()
	home.map_scene.select_station("同济大学")
	await tick()
	check(d.active_id=="B09","first comparison")
	var panel = home.map_scene.view.get_node("InfoPanelViewportContainer/InfoPanelViewport/InfoPanel")
	var move = panel.get_node("MoveButton")
	check(move.disabled, "comparison must finish before departure")
	home.map_scene.select_station("国权路")
	await tick()
	check(d.active_id=="B10","second comparison")
	check(move.disabled and move.material != null and panel.get_node("DemandScroll/DemandList").get_child_count() > 0, "Guoquan prices stay visible with a gray, locked button")
	home.map_scene.travel()
	check(home.map_scene.active and s.station == original_station and s.car_power == original_power, "direct travel cannot bypass the lesson")
	var all_blocked := true
	for station in home.Rail.STATIONS:
		if station != "同济大学" and s.travel_to(station, 1): all_blocked = false
	check(all_blocked and s.car_power == original_power, "all other destinations blocked before spending power")
	home.map_scene.select_station("四平路")
	check(move.disabled, "an affordable nearby destination is also disabled")
	home.map_scene.select_station("同济大学")
	check(not move.disabled and move.material == null, "Tongji departure restored after switching selections")
	home.map_scene.travel()
	await tick()
	check(d.active_id=="B10News" and s.station=="同济大学","travel leads to news guide")
	var cabin = home.view.get_node("CabinArtwork")
	var led = cabin._hits_layer.get_node("Hit_news")
	check(led.get_rect()==cabin._left_clip.get_rect() and d.ui.prompt.text=="点击查看当日新闻" and d.ui.cabin_frame.visible,"news guide targets ticker")
	await tick(8)
	var point: Vector2 = led.get_global_rect().get_center() / 3.0
	check(root.get_visible_rect().has_point(point),"guided LED is on screen")
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	for pressed in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = point
		click.global_position = point
		root.push_input(click,true)
	await tick()
	check(home.map_scene.screen=="news" and s.has_story("news_read"),"LED opens daily news")
	home.map_scene.close_news()
	await tick()
	check(d.active_id=="B11" and home.screen=="cabin" and not home.map_scene.active,"return directly to station lesson")
	flush("B11")
	check(d.active_id=="B11","old trade cannot satisfy new trade")
	home.show_trade()
	await tick()
	home.show_cabin()
	await tick()
	check(d.active_id=="B13" and not s.has_story("sold"),"no sale route")
	flush("B13")
	flush("B14")
	check(s.charge_car(10)>0,"teaching charge")
	await tick()
	check(d.active_id=="B15","charged")
	home.show_skills()
	await tick()
	check(d.active_id=="B16","skills page")
	flush("B16")
	check(s.has_story("independent") and s.auto_repair_level==0,"hang up without paying tuition")
	check(s.tutorial_allows_travel("国权路"), "other stations unlock on completion")
	home.show_cabin()
	home.use_hotspot("gear")
	home.confirm_departure()
	await tick()
	flush("D01")
	for i in 40:
		if not s.add_supply("aaa","bag"): break
	check(s.first_free_placement("suit_cell","bag").is_empty(),"no remaining cell space")
	var surface = home.surface_block
	street = surface.current_street
	var child = street.get_node("Middle/地库/Middle/钼钼")
	surface.player_x = street.get_node("Middle/地库入口").position.x
	key(KEY_E)
	await tick()
	check(s.station == "同济大学" and child.is_visible_in_tree() and d.active_id.is_empty(), "second outing, child waits in Tongji garage")
	for i in 50:
		if surface.in_reach(child): break
		surface.move_horizontal(-1.0, 0.06)
	surface.update_interaction_visuals()
	await tick()
	check(surface.interaction().get("piece") == child and child.outline == null and home.surface_prompt.text == "[E] 交谈" and d.active_id.is_empty(), "approach only shows a prompt until E is pressed")
	key(KEY_B)
	key(KEY_E)
	check(home.view.pack_open and d.active_id != "D02", "no interaction through backpack")
	key(KEY_B)
	key(KEY_E)
	await tick()
	check(d.active_id == "D02" and d.ui.style == "portrait", "E opens the first meeting")
	flush("D02")
	d.select(0)
	flush("D03")
	flush("D04")
	check(d.choices.size()==2 and d.choices[0].action=="use_gift","full pack offers direct use")
	d.select(1)
	check(home.view.pack_open and not d.ui.blocking,"can rearrange pack")
	home.view.set_pack_open(false)
	await tick()
	flush("D04")
	check(d.ui.controls.visible and not s.has_story("cell"),"recheck gift after organizing")
	d.select(0)
	flush("D05")
	flush("D06")
	d.select(0)
	flush("D06a")
	flush("D08")
	check(s.has_story("cell") and d.carry("ration").is_empty(),"cell counted and food consumed")
	check(not child.visible and s.has_story("companion"), "joining leaves no duplicate child")
	surface.player_x = street.to_local(street.get_node("Middle/地库/Middle/地库出口").global_position).x
	key(KEY_E)
	home.extract_from_block(s.station)
	await tick()
	check(d.active_id == "D11" and not d.spot.visible, "timely return starts naming before move-in")
	flush("D11")
	flush("D12")
	d.submit("钼钼")
	flush("D13")
	d.submit("阿锈")
	flush("D14")
	await tick()
	check(d.spot.visible and s.has_story("resident") and not s.has_story("companion"), "after naming the child lives in the cabin")
	d.player.position.x = d.spot.position.x - 220
	await tick()
	key(KEY_E)
	check(d.active_id == "E01", "resident now offers cabin dialogue")
	home.queue_free()
	await tick()
	print("STORY_LESSON: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
