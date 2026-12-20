extends SceneTree
var failures := 0
var checks := 0
var button_events := 0
var backdrop_events := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run")
func click(control: Control) -> void:
	await process_frame
	var at := control.get_global_rect().get_center()
	if control.get_viewport() != root:
		at = control.get_viewport().get_parent().get_global_transform_with_canvas() * at
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await process_frame
	await process_frame
func open_and_close(home, context: String) -> void:
	var button: Control = home.get_node("SettingsButton")
	if home.screen == "cabin" and home.use_authored_cabin:
		button = home.view.get_node("CabinArtwork/ViewportContainer/Viewport/Root3840/SettingsBtn")
	elif home.screen == "surface":
		button = home.view.get_node("PsdHudOverlay/ViewportContainer/Viewport/Root3840/PauseBtn")
	await click(button)
	check(is_instance_valid(home.settings_panel) and paused, "real settings click opens paused panel: " + context)
	if not is_instance_valid(home.settings_panel): return
	var panel = home.settings_panel.get_node("SettingsViewportHost/ViewportContainer/Viewport/Root3840")
	check(panel.get_node("Volume").visible and panel.get_node("Fullscreen").visible, "settings controls visible: " + context)
	await click(panel.get_node("CloseTopBtn"))
	check(not is_instance_valid(home.settings_panel) and not paused, "real close button resumes game: " + context)
func run() -> void:
	root.size = Vector2i(1280,720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	home.use_authored_cabin = false
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	home.state.station = "四平路"
	await process_frame
	check(home.get_node("SettingsButton").get_parent() == home and home.get_node("SettingsButton").owner == home, "settings button is a saved direct child of home scene")
	home.show_cabin()
	home.get_node("SettingsButton").gui_input.connect(func(event):
		if event is InputEventMouseButton: button_events += 1)
	home.home_backdrop.gui_input.connect(func(event):
		if event is InputEventMouseButton: backdrop_events += 1)
	await open_and_close(home,"home")
	check(button_events == 2 and backdrop_events == 0, "settings receives mouse press/release without backdrop interception")
	home.show_locker()
	await open_and_close(home,"storage")
	home.show_cabin()
	await open_and_close(home,"refreshed home")
	home.use_authored_cabin = true
	home.show_cabin()
	await process_frame
	await open_and_close(home, "authored cabin")
	home.use_hotspot("gear")
	home.confirm_departure()
	await process_frame
	await open_and_close(home, "exploration")
	home.view.set_pack_open(true)
	await open_and_close(home, "exploration with equipment")
	check(home.surface_pack.visible and home.surface_block.inspecting_pack, "equipment view survives pause")
	home.queue_free()
	await process_frame
	print("SETTINGS_INPUT: %d checks, %d failures" % [checks,failures])
	if failures == 0: print("SETTINGS_INPUT_OK")
	quit(1 if failures else 0)
