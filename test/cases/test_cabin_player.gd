extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func click(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	await process_frame
	var cabin = home.view.get_node("CabinArtwork")
	var player = cabin.player
	var start: Vector2 = player.position
	var camera: float = cabin.camera_x
	check(player.is_visible_in_tree() and player.art.texture != null, "casual player visible on the main cabin page")
	# Drive the same update methods deterministically, independent of headless frame rate.
	player.set_physics_process(false)
	cabin.set_process(false)
	player.walk_speed = 200.0
	player.animation_speed = 1.0
	key(KEY_D, true)
	player._physics_process(0.05)
	cabin._process(0.05)
	check(player.position.is_equal_approx(start + Vector2(10, 0)) and player.art.frame >= player.START, "full speed on first D press")
	check(is_equal_approx(camera, cabin.camera_x), "short walk within camera dead zone")
	key(KEY_SHIFT, true)
	player._physics_process(0.05)
	key(KEY_SHIFT, false)
	key(KEY_D, false)
	player._physics_process(0.05)
	check(player.position.is_equal_approx(start + Vector2(20, 0)), "no sprint or coasting on release")
	for i in 60: player.walk(0.0, 1.0/60)
	check(player.art.frame > 0 and player.art.frame < player.START, "settles into breathing idle")
	player.animation_speed = 2.0
	player.walk(1.0, 0.05)
	check(player.art.frame == player.START + 6 and is_equal_approx(player.position.x, start.x + 30), "animation multiplier independent of displacement")
	key(KEY_LEFT, true)
	for i in 160:
		player._physics_process(0.05)
		cabin._process(0.05)
	key(KEY_LEFT, false)
	check(player.art.flip_h and not player.walking and player.art.frame < player.START, "left arrow faces left and idles against wall")
	check(is_equal_approx(cabin.camera_x, cabin.clamp_center(-10000)) and player.position.x < cabin.camera_x, "camera stops before left wall")
	var y: float = player.position.y
	player.scale = Vector2(1.25, 1.25)
	player.hitbox.shape.size.x = 100.0
	player.hitbox.position.x = 10.0
	for i in 180:
		player.walk(1.0, 0.05)
		cabin._process(0.05)
	check(is_equal_approx(player.position.x, player.walk_limits.y - 75.0) and player.position.y == y, "scaled and offset collision shape controls right limit")
	check(is_equal_approx(cabin.camera_x, cabin.clamp_center(10000)) and player.position.x > cabin.camera_x, "camera stops before right wall")
	var at_wall: float = player.position.x
	cabin.pan_by(-10000)
	cabin._process(1.0)
	check(player.position.x == at_wall and cabin.target_x == cabin.clamp_center(-10000), "manual pan does not move player")
	player.walk(-1, 0.1)
	cabin._process(1.0)
	check(cabin.target_x == cabin.clamp_center(10000), "walking resumes follow after a pan")
	player.position.x = 800.0
	cabin._process(1.0)
	var pose: Dictionary = cabin.capture_view()
	var door: Button = cabin.get_node("Art/门/Hit")
	click(door.get_global_rect().get_center())
	await process_frame
	check(home.screen == "gear", "click reaches door behind player")
	var backdrop = home.view.get_node("CabinArtwork")
	check(not backdrop.player.can_process() and backdrop.capture_view() == pose, "modal freezes the same position and view")
	home.show_cabin()
	var restored = home.view.get_node("CabinArtwork")
	check(restored.capture_view() == pose, "closing panel retains position, facing and camera")
	check(restored.player.hitbox.shape.size.x != 100.0, "collision changes are instance local")
	check(restored.is_editable_instance(restored.player), "collision child is editable in the cabin scene")
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(20, 350)
	wall.add_child(shape)
	wall.position = Vector2(960, y - 150)
	restored.art.add_child(wall)
	restored.player.set_physics_process(false)
	await physics_frame
	await physics_frame
	restored.player.walk(1.0, 1.5)
	check(absf(restored.player.position.x - 908) < 1.0, "native body stops at an added static obstacle under camera zoom")
	home.state.carriage_count = 2
	home.show_cabin()
	var train = home.home_backdrop
	var rider = train.player
	check(rider.is_visible_in_tree() and rider.can_process(), "expanded train uses the same cabin player")
	train.set_process(false)
	rider.set_physics_process(false)
	for i in 180:
		rider.walk(1.0, 0.1)
		train._process(0.1)
	check(home.focused_carriage == 1 and train.offset.is_equal_approx(train.target_for_carriage(1)), "camera follows across cars and clamps to the last centre")
	var end: float = rider.position.x
	home.show_cabin()
	check(is_equal_approx(home.home_backdrop.player.position.x, end), "expanded train retains position across redraw")
	home.construction.enter()
	check(not home.construction.backdrop.player.visible and not home.construction.backdrop.player.can_process(), "renovation has no active player")
	home.construction.deactivate()
	home.process_mode = Node.PROCESS_MODE_INHERIT
	home.queue_free()
	await process_frame
	print("CABIN_PLAYER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
