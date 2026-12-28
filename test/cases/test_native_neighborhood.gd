extends SceneTree

const District = preload("res://scenes/exploration/authored/street_district.tres")
const Native = preload("res://scripts/exploration/authored_surface.gd")
const Piece = preload("res://scripts/exploration/street_piece.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var scenes := District.station_scenes()
	var names := scenes.keys()
	names.sort()
	var expected := ["四平路", "海伦路", "邮电新村", "同济大学", "五角场", "四川北路"]
	expected.sort()
	check(names == expected and District.issues().is_empty(), "district contains six stations with valid IDs and pairs")
	for name in names:
		var room: Node2D = scenes[name].instantiate()
		for path in ["Rear/背景", "Middle/街道路面", "Middle/建筑1/Exterior/外立面",
			"Middle/障碍物/Body/Shape", "Middle/地铁站/Interaction/Shape", "Middle/地铁站/Arrival",
			"Middle/地库", "Front/前景路中隔"]:
			check(room.has_node(path), "%s has editable node %s" % [name, path])
		check(room.is_editable_instance(room.get_node("Middle/障碍物")), "obstacle children editable at station-instance level")
		room.free()
	verify_saved_overrides(scenes["邮电新村"])
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	home.loadout = {"light":true,"heavy":true,"crowbar":false,"wrench":false}
	home.state.installed_charge = 100
	home.state.collected["邮电新村"] = [0]
	home.state.station = "南京东路"
	home.show_gear()
	check(home.view.find_child("ConfirmDeparture", true, false).disabled, "unbuilt station has a disabled player departure button")
	home.confirm_departure()
	check(not home.state.trip_active and home.state.debt == 0, "direct native departure rejects an unbuilt station without charging")
	for name in names:
		home.state.station = name
		home.show_gear()
		var departure := home.view.find_child("ConfirmDeparture", true, false) as Button
		check(departure != null and not departure.disabled, "%s has an enabled native departure" % name)
		departure.pressed.emit()
		var native := home.surface_block as Native
		check(native != null and native.current_street.scene_file_path == scenes[name].resource_path, "%s loads its own authored scene" % name)
		if native == null:
			continue
		native.set_process(false)
		check(native.rooms.size() == 8 and native.passages.size() == 4 and native.warnings.is_empty(), "eight rooms and four valid bidirectional links")
		if name == "邮电新村":
			verify_neighborhood(native, home.state)
			await verify_migrated_content(native, home)
		if name == "四平路":
			verify_drop_path(native, home.state)
		var station: Piece = native.station_nodes[name]
		native.player_x = station.area_bounds(native.current_street, "Interaction/Shape").get_center().x
		native.interact()
		var dialog := home.view.find_child("StationConfirmation", true, false) as ConfirmationDialog
		check(dialog != null, "authored station displays an extraction confirmation")
		if dialog != null:
			dialog.confirmed.emit()
		check(home.screen == "cabin" and home.state.station == name, "extraction returns to the matching station")
		if home.state.trip_active:
			home.state.end_trip()
		await process_frame
	home.free()
	await create_timer(0.12).timeout
	if failures == 0:
		print("NATIVE_NEIGHBORHOOD_OK")
	quit(1 if failures else 0)

func verify_saved_overrides(scene: PackedScene) -> void:
	var room := scene.instantiate()
	var other := scene.instantiate()
	var art := room.get_node("Middle/障碍物/Art") as Sprite2D
	var body := room.get_node("Middle/障碍物/Body/Shape") as CollisionShape2D
	var area := room.get_node("Middle/地铁站/Interaction/Shape") as CollisionShape2D
	var arrival := room.get_node("Middle/地铁站/Arrival") as Marker2D
	var rat := room.get_node("Middle/变异老鼠") as Piece
	var cabinet := room.get_node("Middle/建筑1/Interior/服务站储物柜") as Piece
	var original_width: float = other.get_node("Middle/障碍物/Body/Shape").shape.size.x
	art.position += Vector2(27, -8)
	body.shape.size.x += 26
	area.position.x += 75
	arrival.position.x += 45
	rat.position.x += 30
	rat.get_node("Hitbox/Shape").shape.size.x = 72
	cabinet.loot_weights = {"water": 2.0}
	cabinet.loot_rolls = 3
	check(float(other.get_node("Middle/障碍物/Body/Shape").shape.size.x) == original_width, "editing a collision resource does not change another scene instance")
	var saved := PackedScene.new()
	check(saved.pack(room) == OK, "Godot packs the edited authored room")
	var path := "user://metro-native-neighborhood-%d.tscn" % Time.get_ticks_usec()
	check(ResourceSaver.save(saved, path) == OK, "Godot saves the native room")
	var reopened := (ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
	check(reopened.get_node("Middle/障碍物/Art").position == art.position, "texture position survives saving and reopening")
	check(reopened.get_node("Middle/障碍物/Body/Shape").shape.size.x == body.shape.size.x, "collision size survives saving and reopening")
	check(reopened.get_node("Middle/地铁站/Interaction/Shape").position == area.position, "interaction region survives saving and reopening")
	check(reopened.get_node("Middle/地铁站/Arrival").position == arrival.position, "landing point survives saving and reopening")
	check(reopened.get_node("Middle/变异老鼠").position == rat.position and reopened.get_node("Middle/变异老鼠/Hitbox/Shape").shape.size.x == 72, "enemy spawn and hitbox survive saving and reopening")
	var reopened_cabinet: Piece = reopened.get_node("Middle/建筑1/Interior/服务站储物柜")
	check(reopened_cabinet.loot_rolls == 3 and reopened_cabinet.loot_weights.get("water") == 2.0, "cabinet drop weights and rolls survive saving and reopening")
	reopened.free()
	other.free()
	room.free()
	DirAccess.remove_absolute(path)

func verify_neighborhood(native: Native, state: RefCounted) -> void:
	var postal = native.current_street
	var deadline: int = state.trip_deadline_ms
	for pair in ["postal_hailun", "postal_siping", "postal_street_two"]:
		var link: Piece = native.passages[pair][0][1]
		var other: Array = native.destination(link)
		check(link.name == StringName("前往" + other[0].display_name) and other[1].name == StringName("前往" + postal.display_name), "existing endpoints are named for their destination")
		var destination: Vector2 = other[1].arrival(other[0])
		native.player_x = link.area_bounds(postal, "Interaction/Shape").get_center().x
		native.interact()
		check(native.current_street == other[0] and is_equal_approx(native.player_x, destination.x), "crossing uses the opposite native marker")
		if pair == "postal_street_two":
			var side_street: Node2D = native.current_street
			var link_to_third: Piece = side_street.get_node("Middle/前往街道 3")
			var third_end: Array = native.destination(link_to_third)
			native.player_x = link_to_third.area_bounds(side_street, "Interaction/Shape").get_center().x
			native.interact()
			check(native.current_street == third_end[0] and native.current_street.identity() == "street_three", "second street links to the third street")
			var third_back: Piece = third_end[1]
			native.player_x = third_back.area_bounds(native.current_street, "Interaction/Shape").get_center().x
			native.interact()
			check(native.current_street == side_street, "third street return preserves the trip")
		var back: Piece = other[1]
		native.player_x = back.area_bounds(native.current_street, "Interaction/Shape").get_center().x
		native.interact()
		check(native.current_street == postal and state.trip_deadline_ms == deadline, "returning keeps the same expedition timer")
	check(native.minimap_window().cells.size() == 4 and native.minimap_window().links.size() == 3, "postal minimap includes the three reachable neighboring rooms")
	var obstacle: Piece = postal.get_node("Middle/障碍物")
	var bound := obstacle.area_bounds(postal, "Body/Shape")
	native.player_x = bound.position.x - 80.0
	native.move_horizontal(1.0, 2.0, true)
	check(is_equal_approx(native.player_x, bound.position.x - 8.0), "authored obstacle shape blocks horizontal sprinting")
	var door: Piece = postal.get_node("Middle/建筑1")
	native.player_x = door.area_bounds(postal, "Interaction/Shape").get_center().x
	native.interact()
	check(native.inside == door and door.get_node("Interior").visible, "authored building range activates the interior")
	var exit_piece: Piece = door.get_node("Interior/出口")
	native.player_x = exit_piece.area_bounds(postal, "Interaction/Shape").get_center().x
	native.update_interaction_visuals()
	var border := native.interaction_border
	check(is_instance_valid(border) and border.get_parent() == exit_piece and border.z_as_relative and border.z_index == 0, "textureless exit border uses the exit's draw depth")
	if is_instance_valid(border):
		var first := postal.to_local(border.to_global(border.points[0]))
		check(first.is_equal_approx(exit_piece.area_bounds(postal, "Interaction/Shape").position), "border remains aligned with the exit's interaction area")
	native.interact()
	check(native.inside == null and door.get_node("Exterior").visible, "authored exit returns to the facade")

func verify_migrated_content(native: Native, home: Control) -> void:
	var state: RefCounted = home.state
	var street := native.current_street
	var odds := native.LOOT.filter(func(point): return point.has("cabinet"))
	check(odds.size() == 10, "the ten legacy cabinet rolls have native placements")
	var car: Piece = street.get_node("Middle/宿舍轿车")
	native.player_x = car.area_bounds(street, "Interaction/Shape").get_center().x
	check(native.nearby_vehicle() == "dorm_sedan" and car.get_node("Art").texture.resource_path.ends_with("authored/street/car.png"), "migrated cars use the new art and keep old part-collection IDs")
	var cabinet: Piece = street.get_node("Middle/建筑1/Interior/服务站储物柜")
	var slots: Array = native.loot_slots[cabinet]
	check(state.ground_kind(slots[0]).is_empty() and not state.ground_kind(slots[1]).is_empty(), "old collection slots keep looted contents depleted without clearing other rolls")
	check(not native.can_take(slots[1]), "the cabinet cannot be looted through the facade")
	var door: Piece = street.get_node("Middle/建筑1")
	native.player_x = door.area_bounds(street, "Interaction/Shape").get_center().x
	native.interact()
	native.player_x = cabinet.area_bounds(street, "Interaction/Shape").get_center().x
	native.update_interaction_visuals()
	check(is_instance_valid(native.interaction_outline) and native.interaction_outline.visible and native.interaction_outline.get_parent() == cabinet.get_node("Art"), "reachable cabinet highlights its original sprite")
	check(native.interaction_outline.z_as_relative and native.interaction_outline.z_index == 0, "shared outline draws at the artwork's depth")
	native.interact()
	var panel := home.view.interaction_panels.get_children().back() as Control
	check(native.inspecting_container and panel.get_script() == preload("res://scripts/exploration/container_panel.gd"), "native cabinet opens the actual container panel")
	var layer := panel.get_parent().get_parent() as CanvasLayer
	check(layer != null and layer.layer > 0 and panel.get_canvas() != home.view.get_node("PsdHudOverlay").get_canvas(), "cabinet contents render above the exploration HUD")
	if native.inspecting_container:
		check(not native.interaction_outline.visible, "opening the cabinet hides the world highlight")
		home.view.set_pack_open(true)
		panel.take_all_items()
		check(state.ground_kind(slots[1]).is_empty() and 9 in state.collected.get("邮电新村", []), "take all transfers the remaining cabinet roll and keeps its collection state")
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		home._input(escape)
		await process_frame
		check(not native.inspecting_container and not is_instance_valid(panel), "Escape dismisses the cabinet overlay")
		home.view.set_pack_open(false)
	var exit_piece: Piece = door.get_node("Interior/出口")
	native.player_x = exit_piece.area_bounds(street, "Interaction/Shape").get_center().x
	native.interact()
	check(native.enemies.size() == 1, "legacy mutant rat is spawned in the native district")
	var enemy: RefCounted = native.enemies.front()
	var deadline: int = state.trip_deadline_ms
	native.player_x = enemy.x + 8.0
	enemy.alerted = true
	enemy.awareness = 100.0
	native.update_enemies(0.1)
	native.update_enemies(0.03)
	check(state.trip_deadline_ms < deadline and native.motion.slow_remaining > 0, "native monster attacks with the old time deduction and slow effect")
	var npc := preload("res://scenes/exploration/authored/pieces/npc.tscn").instantiate() as Piece
	npc.position = Vector2(570, street.floor_y)
	street.get_node("Middle").add_child(npc)
	native.room_pieces[street].append(npc)
	native.player_x = 570.0
	native.interact()
	check(native.interacting_npc, "a native NPC opens the existing catalogue dialogue")
	if native.interacting_npc:
		home.view.interaction_panels.get_children().back().finish_interaction()
		await process_frame

func verify_drop_path(native: Native, state: RefCounted) -> void:
	var piece: Piece = native.current_street.get_node("Middle/街边废料")
	var slot: int = native.loot_slots[piece][0]
	var route := piece.get_node("DropPath") as Path2D
	check(route.curve.point_count == 2 and native.loot_paths.has(slot), "editable Path2D supplies the native loose drop position")
	var rolled: String = state.ground_kind(slot)
	check(rolled in ["", "copper", "tools"], "street salvage uses the authored weighted loot table")
	native.player_x = native.interaction_bounds(piece, slot).get_center().x
	check(native.can_take(slot), "path-generated drop interaction follows the actual spawn position")
	if not rolled.is_empty():
		native.update_interaction_visuals()
		check(native.interaction_outline.get_parent() == native.loot_paths[slot].art, "loose loot highlights its generated sprite")
