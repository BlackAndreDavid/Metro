extends SceneTree

var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func click(node: Control) -> void:
	await process_frame
	var at := node.get_global_rect().get_center()
	var viewport := node.get_viewport()
	while viewport is SubViewport:
		var container := viewport.get_parent() as SubViewportContainer
		at = container.get_global_transform_with_canvas() * at
		viewport = container.get_viewport()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		root.push_input(ev)
	await process_frame

func settle() -> void:
	for i in 18: await process_frame

func capture(name: String) -> void:
	var dir := OS.get_environment("METRO_CAPTURE_DIR")
	if dir.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(name + ".png"))

func run() -> void:
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var s = home.state
	s.station = "复旦大学"
	s.car_power = 40.0
	s.account = 11.0
	s.day = 5
	home.show_map()
	var map = home.map_scene
	map.select_station("抚顺路")
	await settle()
	var panel = map._info_panel()
	var emergency = panel.get_node("EmergencyButton")
	var move = panel.get_node("MoveButton")
	check(move.disabled and emergency.visible and s.route_shortfall("抚顺路") == 20, "exact shortage on blackout day")
	await capture("emergency-route")
	await click(emergency)
	check(is_instance_valid(map.emergency_panel), "route opens quote")
	if not is_instance_valid(map.emergency_panel):
		quit(1)
		return
	var body = map.emergency_panel._body
	check(body.get_node("Price").text.contains("40") and body.get_node("Balance").text.contains("29"), "double price and exact credit before purchase")
	await capture("emergency-cost")
	await click(body.get_node("Cancel"))
	check(not map.emergency_panel and s.car_power == 40 and s.account == 11 and s.debt == 0, "cancel has no cost")
	await click(emergency)
	body = map.emergency_panel._body
	await click(body.get_node("BuyPower"))
	check(s.station == "复旦大学" and s.car_power == 60 and s.account == 0 and s.debt == 29, "one purchase, no automatic departure")
	check(not emergency.visible and not move.disabled and s.charger_used.is_empty(), "ordinary supply unchanged, travel enabled")
	var copy = home.State.new()
	check(copy.load_data(JSON.parse_string(JSON.stringify(s.save_data())), home.Rail.STATIONS.keys()) and copy.debt == 29 and copy.car_power == 60, "save and reload")
	await click(move)
	check(s.station == "抚顺路" and s.car_power == 0 and not map.active, "explicit travel")
	await settle()
	home.view.get_node("CabinArtwork")._on_charging_clicked()
	await settle()
	var overlay = home.active_overlay_ui
	body = overlay._body
	check(overlay.battery_mode and body.has_node("SwitchPower"), "battery panel retained at a non-charger station")
	await click(body.get_node("SwitchPower"))
	await capture("emergency-cabin")
	await click(body.get_node("More"))
	check(body.get_node("Price").text.contains("80"), "adjust amount")
	await click(body.get_node("Less"))
	await click(body.get_node("BuyPower"))
	check(s.debt == 89 and s.car_power == 30 and overlay.battery_mode and not overlay._emergency, "one stop on credit, return to batteries")
	var lamp = s.locker.filter(func(e): return e.kind == "flashlight")[0]
	check(s.place({"source": "locker", "id": lamp.id, "rotated": false}, "pocket", Vector2i.ZERO), "equip flashlight")
	s.spare_battery().charge = 50
	check(s.replace_battery().is_empty() and s.installed_charge == 50, "insert half-full cell")
	overlay.refresh()
	await click(body.get_node("BatBtn_%d" % s.NO_CELL))
	check(s.installed_charge == 100 and s.car_power == 29, "battery charging preserved")
	home.close_overlay_ui()
	s.station = "四平路"
	s.day = 1
	s.account = 80
	s.world_seed = 1
	for i in 100:
		if s.charger_stock(s.station) >= 30: break
		s.world_seed += 1
	var available: float = s.charger_stock(s.station)
	home.view.get_node("CabinArtwork")._on_charging_clicked()
	await settle()
	body = home.active_overlay_ui._body
	check(body.has_node("BtnBg_1") and not body.has_node("CustomChargeBtn"), "fixed presets without custom input")
	await click(body.get_node("SwitchBattery"))
	check(home.active_overlay_ui.battery_mode and body.has_node("Cell_%d" % s.NO_CELL), "station charger also reaches lamp batteries")
	await click(body.get_node("SwitchBattery"))
	await click(body.get_node("Btn_0"))
	check(s.car_power == 59 and s.account == 50 and s.charger_stock(s.station) == available - 30, "normal price and quota")
	await click(body.get_node("SwitchPower"))
	await click(body.get_node("BuyPower"))
	check(s.car_power == 89 and s.debt == 99 and s.charger_stock(s.station) == available - 30, "emergency at a normal charger")
	home.close_overlay_ui()
	s.car_power = 499.5
	check(s.buy_emergency_power(100) == 0.5 and s.car_power == 500 and s.debt == 100, "only pay for space remaining")
	check(s.buy_emergency_power(30) == 0 and s.debt == 100, "cannot overfill")
	s.car_power = 0
	for value in [-10.0, 0.0, INF, NAN]:
		check(s.buy_emergency_power(value) == 0, "invalid quantity")
	s.story.enabled = true
	s.story.node = "B10"
	check(s.route_shortfall("国权路") == 0 and s.route_shortfall("同济大学") == 30, "tutorial restrictions")
	var guoquan = home.State.new()
	guoquan.station = "国权路"
	guoquan.day = 1
	guoquan.account = 60
	guoquan.car_power = 0
	for seed_value in range(1, 101):
		guoquan.world_seed = seed_value
		if guoquan.daily_charger_supply(guoquan.station) >= 30: break
	var stock: float = guoquan.daily_charger_supply(guoquan.station)
	check(guoquan.has_charger("国权路") and guoquan.charger_stock("国权路") == stock, "Guoquan Road has a regular charger")
	check(guoquan.charge_car(30) == 30 and guoquan.account == 30 and guoquan.car_power == 30, "Guoquan Road charges at the regular price")
	var saved = home.State.new()
	check(saved.load_data(JSON.parse_string(JSON.stringify(guoquan.save_data())), home.Rail.STATIONS.keys())
		and saved.charger_stock("国权路") == stock - 30, "Guoquan Road quota persists across reloads")
	guoquan.day = guoquan.BLACKOUT_INTERVAL
	check(guoquan.charge_car(30) == 0 and guoquan.account == 30, "blackouts also suspend the Guoquan Road charger")
	var lesson = home.State.new()
	lesson.station = "同济大学"
	lesson.mark_story("returned")
	check(lesson.charge_car(30) == 30, "tutorial quota")
	var reloaded = home.State.new()
	check(reloaded.load_data(JSON.parse_string(JSON.stringify(lesson.save_data())), home.Rail.STATIONS.keys()) and reloaded.has_story("charged"), "tutorial power use reloads")
	s.trip_active = true
	check(s.buy_emergency_power(30) == 0 and s.car_power == 0 and s.debt == 100, "no charging outside")
	home.queue_free()
	await process_frame
	print("EMERGENCY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
