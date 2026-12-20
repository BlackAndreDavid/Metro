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
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = at
	down.global_position = at
	root.push_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at
	up.global_position = at
	root.push_input(up)
	await process_frame


func run() -> void:
	var capture_dir := OS.get_environment("METRO_CAPTURE_DIR")
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	current_scene = home
	await process_frame

	# 1. Non-Tongji station locks enrollment and hints to go to Tongji University
	home.state.station = "邮电新村"
	home.state.account = 200.0
	home.state.auto_repair_level = 0
	home.show_skills()
	await process_frame
	await process_frame

	var page = home.view
	var r: Control = page.get_node("ViewportContainer/Viewport/Root3840")
	check(home.screen == "skills" and page.scene_file_path == "res://scenes/ui/skills_page.tscn", "skills page opens PSD scene")
	var btn1_locked: Button = r.get_node("CoursesLayer/EnrollBtn_1")
	check(btn1_locked.disabled, "enroll button disabled outside Tongji station")
	check("同济大学" in r.get_node("StatusLabel").text, "status hints to visit Tongji station")
	check(r.get_node("CoursesLayer/CourseBadge_1").text == "20度", "level 1 badge displays live fee 20度")
	check(r.get_node("LeftWheelsLayer").get_child_count() == 0, "level 0 shows no left wheels or axles")

	# 2. At Tongji University with level 0 -> enroll level 1 via real click
	home.state.station = "同济大学"
	home.show_skills()
	await process_frame
	await process_frame

	var btn1: Button = r.get_node("CoursesLayer/EnrollBtn_1")
	check(not btn1.disabled, "enroll button enabled at Tongji with sufficient balance")
	await _click_vp(btn1)
	await process_frame
	check(home.state.auto_repair_level == 1, "clicking enroll advances auto_repair_level to 1")
	check(is_equal_approx(home.state.account, 180.0), "level 1 deducts 20度")
	check(r.get_node("CoursesLayer/CourseBadge_1").text == "已学会", "level 1 badge switches to 已学会")
	check(r.get_node("CoursesLayer/ThumbIcon_1") != null, "level 1 learned displays thumb icon")
	check(r.get_node("CoursesLayer/CourseBadge_2").text == "45度", "level 2 badge displays live fee 45度")
	check(r.get_node("LeftWheelsLayer/WheelLeft_1") != null, "level 1 shows wheel_l1")
	check(r.get_node("LeftWheelsLayer/WheelConnect_12") != null, "level 1 shows axle connect 1->2")
	check(r.get_node("LeftWheelsLayer").get_node_or_null("WheelLeft_2") == null, "level 2 wheel hidden while only available")
	check(r.get_node("LeftWheelsLayer").get_node_or_null("WheelConnect_23") == null, "level 2->3 axle hidden while level 3 locked")

	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("skills_level_1.png"))

	# 3. Enroll level 2 & 3
	await _click_vp(r.get_node("CoursesLayer/EnrollBtn_2"))
	await process_frame
	check(home.state.auto_repair_level == 2 and is_equal_approx(home.state.account, 135.0), "level 2 deducts 45度")
	check(r.get_node("LeftWheelsLayer/WheelLeft_2") != null and r.get_node("LeftWheelsLayer/WheelConnect_23") != null, "level 2 shows wheel_l2 and connect 2->3")
	check(r.get_node("CoursesLayer/CourseBadge_3").text == "80度", "level 3 badge displays live fee 80度")

	await _click_vp(r.get_node("CoursesLayer/EnrollBtn_3"))
	await process_frame
	check(home.state.auto_repair_level == 3 and is_equal_approx(home.state.account, 55.0), "level 3 deducts 80度")
	check(r.get_node("LeftWheelsLayer/WheelLeft_3") != null and r.get_node("CoursesLayer/ThumbIcon_3") != null, "level 3 shows wheel_l3 and thumb icon")

	# 4. Return button goes back to cabin
	await _click_vp(r.get_node("ReturnBtn"))
	check(home.screen == "cabin", "return button goes back to cabin")

	home.queue_free()
	await process_frame
	print("SKILLS_PAGE: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("SKILLS_PAGE_OK")
	quit(1 if failures else 0)
