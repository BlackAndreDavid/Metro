extends SceneTree
const State = preload("res://scripts/cabin_state.gd")
const Catalog = preload("res://scripts/items/furniture_catalog.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	load(get_script().resource_path.get_base_dir()+"/support/furniture_fixtures.gd").canonical_profile()
	call_deferred("run")
func run() -> void:
	var expected := {"computer": Vector2i(3,2), "locker": Vector2i(3,12), "door": Vector2i(8,12), "bed": Vector2i(8,2), "screen": Vector2i(4,3)}
	for kind in expected: check(Catalog.DEFINITIONS[kind].grid_size == expected[kind], "explicit footprint: " + kind)
	check(Catalog.CELL_SIZE.x == Catalog.CELL_SIZE.y, "furniture cells are square")
	check(Catalog.placement_rect("locker",Catalog.default_placement("locker")).size.is_equal_approx(Vector2(3,12) * Catalog.CELL_SIZE), "locker display occupies 3x12 square cells")
	check(Catalog.placement_rect("door",Catalog.default_placement("door")).size.is_equal_approx(Vector2(8,12) * Catalog.CELL_SIZE), "door display occupies 8x12 square cells")
	var grid := Catalog.floor_rect(0)
	check(grid.position.is_equal_approx(Catalog.INTERIOR_RECT.position), "grid reaches left wall and ceiling boundary")
	check(absf(grid.end.x - Catalog.INTERIOR_RECT.end.x) < 0.01 and absf(grid.end.y - Catalog.INTERIOR_RECT.end.y) < 0.25, "grid covers interior through right wall and floor boundary")
	check(Catalog.CELL_SIDE > 26 and Catalog.CELL_SIZE.x == Catalog.CELL_SIZE.y, "larger cells stay square")
	check(Catalog.placement_rect("bed",Catalog.default_placement("bed")).size.is_equal_approx(Vector2(8,2) * Catalog.CELL_SIZE), "bed display occupies 8x2 square cells")
	var state := State.new()
	check(not state.place_furniture("locker", {"car":0,"x":20,"y":1}).is_empty(), "locker must fit twelve rows")
	check(not state.place_furniture("bed", {"car":0,"x":34,"y":4}).is_empty(), "right edge bounds")
	check(not state.place_furniture("door", {"car":0,"x":8,"y":1}).is_empty(), "door must fit all twelve rows")
	check(not state.place_furniture("computer", {"car":0,"x":9,"y":5}).is_empty(), "floor overlap rejected")
	check(not state.place_furniture("bed", {"car":1,"x":0,"y":0}).is_empty(), "missing carriage rejected")
	check(not state.place_furniture("screen", {"car":0,"x":0,"y":0}).is_empty(), "screen cannot use floor")
	check(not state.place_furniture("locker", {"car":0,"mount":0,"x":0,"y":0}).is_empty(), "ground furniture cannot use mounting plane")
	for mount in range(4):
		check(state.place_furniture("screen", {"car":0,"mount":mount,"x":0,"y":0}).is_empty(), "four independent mounts")
	check(not state.place_furniture("screen", {"car":0,"mount":0,"x":1,"y":0}).is_empty(), "hanging placement uses a centered mount without grid offsets")
	check(state.place_furniture("computer", {"car":0,"x":23,"y":10}).is_empty(), "floor independent of hanging screen")
	var before := state.save_data()
	before.furniture_layout.computer.x = 14
	check(state.furniture_layout.computer.x == 23, "save snapshot does not alias nested placement")
	root.size = Vector2i(1280,720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.use_authored_cabin = false
	root.add_child(home)
	home.show_cabin()
	await process_frame
	var backdrop = home.home_backdrop
	check(backdrop.carriage.get_node("HangingFixtures").get_index() > backdrop.carriage.get_node("FurnitureSlots").get_index(), "hanging visuals and GUI are in front of all ground furniture")
	for name in ["Door","Locker"]:
		var item = backdrop.get_node("Carriage/FurnitureSlots/" + name)
		var bounds := Catalog.placement_rect(name.to_lower(),home.state.furniture_layout[name.to_lower()])
		var raw := Vector2(item.definition.texture.get_size())
		check((item.size * raw / (raw + Vector2(4,4))).is_equal_approx(bounds.size), "sprite size matches occupied grid: " + name)
		item.set_highlighted(true)
		check(item.caption.visible and item.visual.material.get_shader_parameter("highlighted") and item.tooltip_text.is_empty(), "single shared hover: " + name)
	var computer_rect := Catalog.placement_rect("computer",Catalog.default_placement("computer"))
	var visual_rect := Catalog.visual_rect("computer",computer_rect)
	check(visual_rect.get_center().is_equal_approx(computer_rect.get_center()) and visual_rect.size.x < computer_rect.size.x, "computer maintains aspect ratio centered in 3x2 footprint")
	var screen = backdrop.get_node("Carriage/HangingFixtures/Screen")
	check(screen.definition.grid_size == Vector2i(4,3) and screen.get_parent().name == "HangingFixtures", "screen renders on mount plane")
	check(screen.get_node("StationInfo").text == "%s\n%s\n%s" % [home.state.station,home.state.date_text(),home.state.weather()], "screen consistently displays station date and weather")
	for mount in range(4):
		var rect := Catalog.mount_rect(0,mount)
		var hook: Vector2 = Vector2(154,144) + (Catalog.HANGING_ORIGINS[mount] + Vector2(14,0)) * 4
		check(rect.get_center().is_equal_approx(hook) and Catalog.visual_rect("screen",Catalog.placement_rect("screen",{"car":0,"mount":mount,"x":0,"y":0})).get_center().is_equal_approx(hook), "artwork and pointer target are centered on the hook")
	screen.use()
	check(home.screen == "cabin" and not is_instance_valid(home.map_scene), "screen has no map action")
	screen.set_highlighted(true)
	check(screen.caption.visible and home.state.news() in screen.caption.text, "screen hover shows current day information")
	var activations := [0]
	screen.activated.connect(func(): activations[0] += 1)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = screen.get_global_rect().get_center()
		event.global_position = event.position
		root.push_input(event)
	screen.grab_focus()
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	await process_frame
	check(activations[0] == 0 and home.screen == "cabin" and not is_instance_valid(home.map_scene), "screen mouse and keyboard cannot activate map")
	home.show_cabin()
	home.home_backdrop.get_node("Carriage/FurnitureSlots/Locker").use()
	check(home.screen == "locker", "normal locker interaction")
	home.show_cabin()
	home.home_backdrop.get_node("Carriage/FurnitureSlots/Door").use()
	check(home.screen == "gear", "normal door interaction")
	home.queue_free()
	await process_frame
	print("FIXTURE_FLOW: %d checks, %d failures" % [checks, failures])
	if failures == 0: print("FIXTURE_FLOW_OK")
	quit(1 if failures else 0)
