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


func _click_vp(node: Control) -> void:
	await process_frame
	var at := node.get_global_rect().get_center() / 3.0
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		root.push_input(ev)
	await process_frame


func run() -> void:
	var capture_dir := OS.get_environment("METRO_CAPTURE_DIR")
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	current_scene = home
	await process_frame
	home.show_cabin()
	await process_frame
	await process_frame

	var cabin = home.view.get_node_or_null("CabinArtwork")
	check(cabin != null, "authored PSD cabin loaded")
	check(not home.get_node("SettingsButton").visible, "legacy top-right settings button hidden on PSD cabin")
	check(home.view.get_node_or_null("BuildModeButton") == null, "construction/build button removed")
	check(not home.view.get_node("BaseTitle").visible, "legacy BaseTitle hidden")

	var r: Control = cabin.get_node("ViewportContainer/Viewport/Root3840")
	check("邮电新村" in r.get_node("CarriageWorld/LedLayer/CenterClip/CenterLabel").text, "center LED shows current station")
	check("100/500" in r.get_node("CarriageWorld/LedLayer/RightClip/PowerLabel").text, "right LED shows power and balance")
	check(r.get_node("CarriageWorld/DeskSupplies").get_node_or_null("Desk_water") != null, "water bottle placed on desk")
	check(r.get_node("CarriageWorld/DeskSupplies").get_node_or_null("Desk_ration") != null, "ration placed on desk")

	# Hover wall screen -> 技能 label appears
	cabin._on_hotspot_hover("wall_screen", true)
	await process_frame
	var skill_lbl: Label = r.get_node("CarriageWorld/HoverLabelsLayer/HoverLabel_wall_screen")
	check(skill_lbl.visible and skill_lbl.text == "技能", "hovering wall_screen shows 技能 label")
	cabin._on_hotspot_hover("wall_screen", false)

	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("carriage_default_x0.png"))

	# Drink water via desk water bottle (auto-pan + walk opens/triggers action)
	var water_btn: Button = r.get_node("CarriageWorld/DeskSupplies/Desk_water")
	await _click_vp(water_btn)
	await create_timer(0.75).timeout
	check(home.state.drank_today, "clicking water on desk drinks water")
	cabin = home.view.get_node("CabinArtwork")
	r = cabin.get_node("ViewportContainer/Viewport/Root3840")

	# Pan right to expose charging, locker, bed
	cabin.camera_x = cabin.max_scroll_x
	cabin.target_x = cabin.max_scroll_x
	cabin._apply_camera()
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		root.get_texture().get_image().save_png(capture_dir.path_join("carriage_right_end.png"))

	# Bag opens ONLY BagOverlay over live carriage (camera pans automatically)
	cabin.camera_x = 0.0
	cabin.target_x = 0.0
	cabin._apply_camera()
	await process_frame
	await _click_vp(r.get_node("CarriageWorld/HitsLayer/Hit_bag"))
	await create_timer(0.65).timeout
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "BagOverlay", "clicking bag opens ONLY BagOverlay")
	home.close_overlay_ui()
	await process_frame

	# Return to cabin and test charging route (charger station vs non-charger station)
	home.state.station = "邮电新村"  # has charger
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	cabin._on_charging_clicked()
	await process_frame
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "ChargingOverlay", "charging opens ChargingOverlay when station has charger")
	home.close_overlay_ui()

	home.state.station = "同济大学"  # no charger
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	cabin._on_charging_clicked()
	await process_frame
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "BatteryChargingOverlay", "charging opens BatteryChargingOverlay when station has no charger")
	home.close_overlay_ui()

	# Return to cabin and click wall_screen -> skills_page
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	r = cabin.get_node("ViewportContainer/Viewport/Root3840")
	await _click_vp(r.get_node("CarriageWorld/HitsLayer/Hit_wall_screen"))
	await create_timer(0.65).timeout
	check(home.screen == "skills", "clicking wall_screen opens skills page")

	# Return to cabin and click trade_window -> shop trade
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	r = cabin.get_node("ViewportContainer/Viewport/Root3840")
	cabin.camera_x = cabin.max_scroll_x
	cabin.target_x = cabin.max_scroll_x
	cabin._apply_camera()
	await process_frame
	await _click_vp(r.get_node("CarriageWorld/HitsLayer/Hit_trade_window"))
	await create_timer(0.65).timeout
	check(home.screen == "trade", "clicking trade_window opens shop trade page")

	home.queue_free()
	await process_frame
	print("CARRIAGE_UI: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("CARRIAGE_UI_OK")
	quit(1 if failures else 0)
