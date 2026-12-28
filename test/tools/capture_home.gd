extends SceneTree
## Optional graphical check. Requires a rendered Godot driver.
var output := OS.get_environment("METRO_TEST_RESULTS")

func _initialize() -> void:
	call_deferred("run")

func capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(output.path_join(name + ".png"))
	if err != OK:
		push_error("Screenshot failed: " + error_string(err))
		quit(1)

func run() -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Set METRO_TEST_RESULTS and run with a rendered display")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	await create_timer(0.5).timeout
	await capture("home_cabin")
	home.show_locker()
	await capture("home_locker")
	home.close_overlay_ui()
	home.show_trade()
	await capture("station_trade")
	home.show_cabin()
	home.show_map()
	await capture("independent_map")
	home.map_scene.exit()
	await process_frame
	var cabin = home.view.get_node("CabinArtwork")
	var at: Vector2 = cabin._settings_btn.get_global_rect().get_center() / 3.0
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		root.push_input(event)
	await process_frame
	if not is_instance_valid(home.settings_panel):
		push_error("Actual settings button click failed")
		quit(1)
		return
	await capture("home_settings")
	home.close_settings()
	home.queue_free()
	await process_frame
	print("HOME_CAPTURE_OK")
	quit(0)
