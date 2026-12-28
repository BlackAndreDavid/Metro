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


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.global_position = at
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		root.push_input(ev)


func run() -> void:
	var capture_dir := OS.get_environment("METRO_CAPTURE_DIR")
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	current_scene = home
	# Exercise the legacy desktop with contacts available before story gating.
	home.state.story = {"enabled": false}
	home.story.bind_state()
	await process_frame

	home.show_computer()
	await process_frame
	await process_frame
	var desktop = home.view
	check(home.screen == "computer" and is_instance_valid(desktop), "pasocol desktop opens")

	var root3840: Control = desktop.get_node("DesktopViewportContainer/DesktopViewport/Root3840")
	var todo_panel: Control = root3840.get_node("TodoPanel")
	var contact_panel: Control = root3840.get_node("ContactPanel")
	var map_widget: Control = root3840.get_node("MapMiniWidget")

	check(not todo_panel.visible, "todo panel starts collapsed")
	check(not contact_panel.visible, "contact panel starts collapsed")
	check(map_widget.visible, "mini map widget starts open")
	check(map_widget.get_node("MapHeaderLabel").text == "当前位于：四平路", "mini map header shows the new starting station")

	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("pasocol_default_collapsed.png"))

	# Real GUI click on TodoIconBtn (1555, 442 in 3840x2160 -> 518.3, 147.3 in 1280x720)
	_click(Vector2(518.3, 147.3))
	await process_frame
	check(todo_panel.visible, "clicking todo desktop icon opens todo panel")

	# Verify 3 todos generated from state with 1 done (checked) and 2 pending
	var rows := todo_panel.get_node("TodoRows")
	check(rows.get_node_or_null("TodoCheck_0") != null and rows.get_node_or_null("TodoCheck_1") != null and rows.get_node_or_null("TodoCheck_2") != null, "3 todo rows generated")
	var cb0 := rows.get_node("TodoCheck_0") as TextureButton
	var cb1 := rows.get_node("TodoCheck_1") as TextureButton
	check(cb0.texture_normal.resource_path.ends_with("checkbox_checked.png"), "first todo item starts checked (solid box)")
	check(cb1.texture_normal.resource_path.ends_with("checkbox_unchecked.png"), "second todo item starts unchecked")

	# Real GUI click on ContactIconBtn (2323, 440 -> 774.3, 146.7)
	_click(Vector2(774.3, 146.7))
	await process_frame
	check(contact_panel.visible, "clicking contact desktop icon opens contact panel")
	check(contact_panel.get_node("UnreadLabel").text == "有 1 条消息未读", "contact panel displays unread count")

	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("pasocol_both_open.png"))

	# Click second contact row (2880, 630 -> 960.0, 210.0)
	_click(Vector2(960.0, 210.0))
	await process_frame
	check(contact_panel.get_node("UnreadLabel").text == "有 0 条消息未读", "clicking unread contact clears unread count")
	check(contact_panel.get_node("DetailTitle").text == "神秘小孩", "clicking contact updates detail title")

	# Click MapIconBtn (1554, 1674 -> 518.0, 558.0) -> jumps to full PSD metro map
	_click(Vector2(518.0, 558.0))
	await process_frame
	check(is_instance_valid(home.map_scene) and home.map_scene.active, "clicking map desktop icon jumps to full metro map")
	home.map_scene.exit()
	await process_frame

	# Re-open computer and click MapMiniWidget (960, 1660 -> 320.0, 553.3) -> jumps to full PSD metro map
	home.show_computer()
	await process_frame
	await process_frame
	_click(Vector2(320.0, 553.3))
	await process_frame
	check(is_instance_valid(home.map_scene) and home.map_scene.active, "clicking mini map widget jumps to full metro map")
	home.map_scene.exit()
	await process_frame

	home.queue_free()
	await process_frame
	print("PASOCOL_DESKTOP: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("PASOCOL_DESKTOP_OK")
	quit(1 if failures else 0)
