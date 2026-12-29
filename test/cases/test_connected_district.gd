extends SceneTree
## Walk each registered connection both ways, including blocks with no metro station.
const District = preload("res://scenes/exploration/authored/street_district.tres")
const Piece = preload("res://scripts/exploration/street_piece.gd")
var game
var home
var crossed := {}
var failures := 0
var traversals := 0
var photos := ""
var deadline: int
var inventory: Array

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		push_error(message)
	return condition

func picture(label: String) -> void:
	if photos.is_empty(): return
	game.refresh_scene()
	home.update_surface_position()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(photos.path_join(label + ".png"))

func press_e() -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		key.pressed = pressed
		root.push_input(key, true)

func take_exit(piece: Node2D) -> bool:
	var here = game.current_street
	var other: Array = game.destination(piece)
	var label: String = str(here.display_name) + " / " + piece.name
	if not check(other.size() == 2, "Missing return endpoint " + label): return false
	var x: float = piece.area_bounds(here, "Interaction/Shape").get_center().x
	for step in 500:
		var d: float = x - game.player_x
		if absf(d) < 12.0: break
		var before: float = game.player_x
		game.move_horizontal(signf(d), 0.08)
		if is_equal_approx(before, game.player_x): break
	game.refresh_scene()
	home.update_surface_position()
	if not check(game.interaction().get("piece") == piece, "Cannot walk to " + label + " at " + str(x) + ", stopped at " + str(game.player_x)):
		return false
	if piece.pair_id == "walk_sp_tj" and here == game.departure_street: await picture("district-exit")
	press_e()
	if not check(game.current_street == other[0], "E failed to cross " + label): return false
	traversals += 1
	var map: Dictionary = game.minimap_window()
	check(map.cells.size() == game.rooms.size() and map.links.size() == game.passages.size(), "Full district after " + label)
	check(map.cells[Vector2i.ZERO].current and map.cells[Vector2i.ZERO].visited, "Current cell after " + label)
	check(home.state.trip_deadline_ms == deadline and home.state.inventory == inventory, "Preserve expedition and bag " + label)
	if piece.pair_id == "walk_sp_tj" and here == game.departure_street: await picture("district-tongji")
	return true

func walk_network() -> bool:
	var here = game.current_street
	for piece in game.room_pieces[here]:
		if piece.kind != Piece.Kind.LINK or crossed.has(piece.pair_id): continue
		crossed[piece.pair_id] = true
		var other: Array = game.destination(piece)
		if not await take_exit(piece): return false
		if not await walk_network(): return false
		if not await take_exit(other[1]): return false
	return true

func run() -> void:
	photos = OS.get_environment("METRO_CAPTURE_DIR")
	root.size = Vector2i(1280, 720)
	home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	await process_frame
	home.state.account = 2000
	home.state.car_power = 300
	home.use_hotspot("gear")
	# This traversal covers every link, including the high-radiation streets.
	home.gear_page().root3840.get_node("SuitHeavyBtn").pressed.emit()
	home.confirm_departure()
	await process_frame
	game = home.surface_block
	home.set_process(false)
	game.set_process(false)
	deadline = home.state.trip_deadline_ms
	inventory = home.state.inventory.duplicate(true)
	check(District.issues().is_empty() and game.warnings.is_empty(), "All street IDs, coordinates and exit pairs are valid")
	check(game.rooms.size() >= 8 and game.current_street.display_name == "四平路站", "Start in the connected district")
	for closed in ["四川北路", "邮电新村"]:
		check(not game.station_nodes.has(closed) and not District.editor_scenes().has(closed), "Closed station absent: " + closed)
	for room in game.rooms.values():
		check(room.scene_file_path.get_file() not in ["street_1.tscn", "street_2.tscn", "street_3.tscn", "street_sichuan_north_road.tscn"], "Legacy side streets stay outside the district")
	await picture("district-start")
	await walk_network()
	check(game.current_street == game.departure_street, "Return to the starting street")
	check(game.visited.size() == game.rooms.size(), "Every block reachable from Siping")
	check(traversals == game.passages.size()*2, "All passages walkable in both directions")
	print("District: %d/%d blocks, %d pairs, %d traversals, %d failures" % [game.visited.size(),game.rooms.size(),game.passages.size(),traversals,failures])
	game.move_horizontal(0.0, 0.1)
	home.queue_free()
	await process_frame
	if not failures: print("CONNECTED_DISTRICT_OK")
	quit(1 if failures else 0)
