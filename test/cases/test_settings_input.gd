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
func press_escape(echo := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		event.echo = down and echo
		root.push_input(event, true)

func click(control: Control, twice := false) -> void:
	await process_frame
	var at := control.get_global_rect().get_center()
	if control.get_viewport() != root:
		at = control.get_viewport().get_parent().get_global_transform_with_canvas() * at
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	await process_frame
	for pressed in ([true, false, true, false] if twice else [true, false]):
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

func check_exploration_pause(home) -> void:
	home.select_cargo("bag", home.state.inventory[0].id)
	press_escape()
	check(home.selection.is_empty() and home.view.pack_open and not paused, "Esc clears selection first")
	press_escape()
	check(not home.view.pack_open and not paused, "Esc closes the backpack before pausing")
	home.view.show_cabinet("test")
	press_escape()
	check(not home.surface_block.inspecting_container and not paused, "Esc closes a cabinet without pausing")
	await process_frame
	home.view.confirm_station("四平路", "", null)
	press_escape()
	await process_frame
	check(not home.surface_block.interacting_npc and not paused, "Esc cancels extraction without pausing")
	press_escape()
	check(is_instance_valid(home.settings_panel) and paused, "Esc opens settings on an idle street")
	var remaining: int = home.state.remaining_ms()
	press_escape(true)
	await create_timer(0.12).timeout
	check(paused and home.state.remaining_ms() == remaining, "key repeat cannot dismiss pause or consume time")
	press_escape()
	check(not is_instance_valid(home.settings_panel) and not paused, "Esc resumes the street")
	await create_timer(0.06).timeout
	check(home.state.remaining_ms() < remaining, "exploration clock runs after resume")
	home.state.story_pause(true)
	remaining = home.state.remaining_ms()
	press_escape()
	press_escape()
	await process_frame
	check(not paused and home.state.remaining_ms() == remaining, "settings preserve a pre-existing story pause")
	home.state.story_pause(false)

func run() -> void:
	root.size = Vector2i(1280,720)
	check(root.get_theme_font("font", "Label") == load("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"), "project theme uses the regular CJK font")
	check(root.get_theme_font("font", "Button") == load("res://assets/fonts/HarmonyOS_Sans_SC_Bold.ttf"), "buttons use the bold CJK font")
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
	await click(home.gear_page().root3840.get_node("BackBtn"), true)
	check(home.screen == "cabin" and not home.state.trip_active, "back button safely retires the preparation viewport")
	home.use_hotspot("gear")
	var balance: float = home.state.account - home.state.debt
	await click(home.gear_page().root3840.get_node("StartBtn"), true)
	check(home.screen == "surface" and home.state.account - home.state.debt == balance - home.state.suit_rent(false), "double click departs once and charges one rental")
	await open_and_close(home, "exploration")
	home.view.set_pack_open(true)
	await open_and_close(home, "exploration with equipment")
	check(home.surface_pack.visible and home.surface_block.inspecting_pack, "equipment view survives pause")
	await check_exploration_pause(home)
	home.surface_block.interact()
	await click(home.view.get_node("ConfirmExtractOverlay/ViewportContainer/Viewport/Root3840/Modal/OkBtn"), true)
	check(home.screen == "cabin" and not home.state.trip_active and home.state.account - home.state.debt == balance - home.state.suit_rent(false), "double confirmation returns once without extra charges")
	home.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless":
		root.get_node("AudioManager").zone("")
		await create_timer(1.5).timeout
	print("SETTINGS_INPUT: %d checks, %d failures" % [checks,failures])
	if failures == 0: print("SETTINGS_INPUT_OK")
	quit(1 if failures else 0)
