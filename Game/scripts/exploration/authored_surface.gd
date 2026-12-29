extends "res://scripts/surface_block.gd"
## Adapts authored Godot rooms to the existing Home and expedition state.

signal station_confirmation_requested(station: String, message: String, picture: Texture2D)
signal map_cell_entered(display_name: String)
signal zone_requested(marker: Node2D)

const SoundEvents = preload("res://scripts/core/sound_events.gd")
const STEP_BANK = preload("res://scripts/core/sound_bank.gd").EVENTS
const STEP_IDS = {"walk": "step_walk", "run": "step_run"}
const Street = preload("res://scripts/exploration/street_map.gd")
const Piece = preload("res://scripts/exploration/street_piece.gd")
const DROP_DISTANCE := 40.0
const DROP_SCENE := preload("res://scenes/exploration/authored/pieces/pickup.tscn")
const District = preload("res://scripts/exploration/street_district.gd")
const Player = preload("res://scripts/exploration/exploration_player.gd")
@export var district: District
@export_range(0.0, 1.0, 0.005) var garage_ambient_light := 0.02

var rooms: Dictionary = {}
var passages: Dictionary = {}
var map_positions: Dictionary = {}
var garage_entries: Dictionary = {}
var room_keys: Dictionary = {}
var vehicle_ids := {}
var loot_slots: Dictionary = {}
var loot_pieces: Array[Piece] = []
var drop_slots: Array[int] = []
var story_available: Callable
var current_street: Street
var inside: Piece
var active_garage: Street
var entered_garage: Piece
var departure_street: Street
var departure_walk_y := 0.0
var camera_x := 0.0
var camera_y := 0.0
var camera_width := 1.0
var room_pieces: Dictionary = {}
var station_cells: Dictionary = {}
var street_stations: Dictionary = {}
var outlined_pieces: Array[Piece] = []
const StreetLighting = preload("res://scripts/exploration/street_lighting.gd")
const OUTDOOR_BRIGHTNESS := 0.75
var outdoor_colors: Dictionary[CanvasItem, Color] = {}
var warnings: PackedStringArray = []
const CharacterBook = preload("res://scripts/content/content_registry.gd")
const Enemy = preload("res://scripts/exploration/enemy.gd")
const LootTable = preload("res://scripts/exploration/loot_table.gd")
var characters: Dictionary
var enemy_specs: Dictionary = {}
var enemies_by_room: Dictionary = {}
var cabinet_ids: Dictionary = {}
@onready var world: Node2D = $AuthoredRooms
@onready var world_hero: Player = $AuthoredRooms/Explorer

func setup(owner_state: RefCounted, ui_font: Font) -> void:
	state = owner_state
	font = ui_font
	characters = CharacterBook.read_json("res://content/dialogue.json").get("characters", {})
	for spec: Dictionary in CharacterBook.read_json("res://content/enemies.json").get("enemies", []):
		enemy_specs[spec.id] = spec
	shade = ColorRect.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.z_index = 6
	lighting = ShaderMaterial.new()
	lighting.shader = InteriorLight
	shade.material = lighting
	add_child(shade)
	LOOT.clear()
	state.trip_loot.clear()
	state.trip_loot_keys.clear()
	state.vehicle_totals.clear()
	for scene in district.streets:
		if scene != null:
			register_street(scene)
	if rooms.is_empty():
		push_error("The street district must contain at least one valid street.")
		return
	validate_pairs()
	setup_sound()
	world_hero.activate(state.gear.get("heavy", false))
	var start: Street = rooms.values()[0]
	var at := start.spawn()
	for street: Street in rooms.values():
		for piece: Piece in room_pieces[street]:
			if piece.kind == Piece.Kind.STATION and piece.station_name == state.station:
				start = street
				at = piece.arrival(street)
				departure_street = street
				departure_walk_y = at.y
				break
	change_street(start, at)
	for warning in warnings:
		push_warning(warning)

func setup_sound() -> void:
	footstep_audio = AudioStreamPlayer.new()
	footstep_audio.bus = "SFX"
	add_child(footstep_audio)
	for mode in STEP_IDS:
		var stream := load(STEP_BANK[STEP_IDS[mode]].files[0]).duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		footstep_streams[mode] = stream

func register_street(scene: PackedScene) -> void:
	var instance := scene.instantiate()
	var street := instance as Street
	if street == null:
		warnings.append("街道目录有一个场景未绑定街道脚本。")
		if instance != null:
			instance.free()
		return
	var id := street.identity()
	if rooms.has(id):
		warnings.append("街道 ID 重复：" + id)
		street.free()
		return
	rooms[id] = street
	if map_positions.has(street.minimap_cell):
		warnings.append("小地图格重复：" + street.display_name)
	map_positions[street.minimap_cell] = street
	world.add_child(street, true)
	street.hide()
	register_area(street, id)
	for piece: Piece in room_pieces[street]:
		if piece.kind == Piece.Kind.STATION:
			station_nodes[piece.station_name] = piece
			if not street_stations.has(street): street_stations[street] = []
			street_stations[street].append(piece.station_name)
			station_cells[street.minimap_cell] = true
		if piece.kind == Piece.Kind.LINK:
			if piece.pair_id.is_empty():
				warnings.append("切换点缺少编号：" + piece.label_text())
			else:
				if not passages.has(piece.pair_id): passages[piece.pair_id] = []
				passages[piece.pair_id].append([street, piece])
		if piece.kind == Piece.Kind.GARAGE_ENTRY:
			var garage := piece.get_node_or_null(piece.garage_path) as Street
			if garage == null or not street.is_ancestor_of(garage):
				warnings.append("地库入口需要连接所在街道下的地库节点：" + piece.label_text())
				continue
			garage_entries[piece] = garage
			if not room_pieces.has(garage):
				var garage_id := garage.street_id if not garage.street_id.is_empty() else str(street.get_path_to(garage))
				register_area(garage, id + "/garage/" + garage_id, street)

func register_area(room: Street, key: String, parent_street: Street = null) -> void:
	room_keys[room] = key
	var found: Array[Piece] = []
	find_pieces(room, found)
	room_pieces[room] = found.duplicate()
	enemies_by_room[room] = []
	var radiation := 1
	for source: Piece in room_pieces.get(parent_street, found):
		if source.kind == Piece.Kind.STATION:
			radiation = maxi(radiation, Rail.station_info(source.station_name).radiation)
	var special_ids := {}
	var seen_ids := {}
	for piece in found:
		if piece.kind in [Piece.Kind.PICKUP, Piece.Kind.CABINET]:
			var problem := piece.loot_error()
			if piece.refresh_policy != 0:
				if seen_ids.has(piece.stable_id): problem = "稳定编号重复：" + piece.stable_id
				if parent_street != null and room.street_id.is_empty(): problem = "嵌套地库缺少稳定编号。"
				seen_ids[piece.stable_id] = true
			if not problem.is_empty():
				warnings.append(key + "/" + str(room.get_path_to(piece)) + " " + problem)
				piece.hide()
				room_pieces[room].erase(piece)
				continue
		var id := key + "/" + piece_key(room, piece)
		match piece.kind:
			Piece.Kind.VEHICLE:
				var car_id := "street/" + id
				if state.vehicle_totals.has(car_id):
					car_id += "/" + str(room.get_path_to(piece))
				vehicle_ids[piece] = car_id
				state.vehicle_totals[car_id] = piece.vehicle_parts.duplicate()
			Piece.Kind.PICKUP:
				var roll_key: String = state.Refresh.roll_key(state, piece, id)
				var special := piece.special_loot and not piece.story_pickup
				if special:
					if special_ids.has(id):
						id += "/" + str(room.get_path_to(piece))
						roll_key = id
					special_ids[id] = true
				var available: bool = state.station_roll(roll_key, "native-scene-loot", 9999) < roundi(piece.spawn_chance * 10000)
				if piece.story_pickup:
					available = available and story_available.is_valid() and story_available.call("pickup/" + piece.item_kind)
				if special and available:
					piece.item_kind = LootTable.special_pickup(state, piece, roll_key, radiation)
				loot_slots[piece] = LOOT.size()
				add_loot(piece, {"id": id, "special": special}, piece.item_kind if available and state.ITEM_DEFINITIONS.has(piece.item_kind) else "")
			Piece.Kind.CABINET:
				cabinet_ids[piece] = id
				var choices: Array = []
				for kind in piece.loot_weights:
					if state.ITEM_DEFINITIONS.has(kind):
						choices.append({"kind": kind, "weight": piece.loot_weights[kind]})
				for index in piece.loot_rolls:
					var point := {"id": "%s/%d" % [id, index], "cabinet": id, "roll": index, "chance": piece.spawn_chance, "choices": choices}
					var origin: String = state.station if piece.refresh_policy == 0 else state.Refresh.roll_key(state, piece, id)
					add_loot(piece, point, LootTable.roll(state, point, origin, index))
			Piece.Kind.ENEMY:
				register_enemy(room, piece, id)
			Piece.Kind.NPC:
				if piece.character_id == "momo": piece.hide()

func set_garage_child_visible(shown: bool) -> void:
	if active_garage == null: return
	for piece: Piece in room_pieces[active_garage]:
		if piece.kind == Piece.Kind.NPC and piece.character_id == "momo":
			piece.visible = shown

func add_loot(piece: Piece, point: Dictionary, item: String) -> void:
	loot_pieces.append(piece)
	LOOT.append(point)
	state.trip_loot_keys.append(state.Refresh.register(state, piece, point))
	state.trip_loot.append(item if piece.refresh_policy == 0 else state.ItemCatalog.runtime_id(item))

func drop_cargo(selection: Dictionary) -> bool:
	if not inspecting_pack or not is_instance_valid(current_street) or inspecting_vehicle or inspecting_container or interacting_npc:
		return false
	# Reuse collected markers. Static loot and cabinets keep their original slot numbers.
	var slot := loot_pieces.size()
	for index in drop_slots:
		if not state.trip_drops.has(index):
			slot = index
			break
	if not state.drop_on_ground(selection, slot): return false
	var room := active_area()
	var parent: Node2D = inside.get_node("Interior") if inside != null else room
	var piece: Piece
	if slot == loot_pieces.size():
		piece = DROP_SCENE.instantiate()
		parent.add_child(piece)
		drop_slots.append(slot)
		loot_slots[piece] = slot
		loot_pieces.append(piece)
		LOOT.append({"drop": true})
	else:
		piece = loot_pieces[slot]
		room_pieces[LOOT[slot].room].erase(piece)
		if piece.get_parent() != parent: piece.reparent(parent, false)
	LOOT[slot].room = room
	room_pieces[room].append(piece)
	piece.item_kind = state.ground_kind(slot)
	piece.global_position = world.to_global(Vector2(_drop_x(slot), floor_in_street()))
	# Keep the existing pickup glint and show the discarded item at its base.
	var icon := piece.get_node_or_null("DroppedItem") as Sprite2D
	if icon == null:
		icon = Sprite2D.new()
		icon.name = "DroppedItem"
		icon.z_as_relative = false
		icon.z_index = 5
		piece.add_child(icon)
	icon.texture = state.ITEM_DEFINITIONS[piece.item_kind].texture
	if icon.texture:
		var pixels := icon.texture.get_size()
		icon.scale = Vector2.ONE * (44.0 / maxf(pixels.x, pixels.y))
		icon.position.y = -pixels.y * icon.scale.y / 2.0
	piece.get_node("Art").position.y = -42
	update_interaction_visuals()
	return true

func _drop_x(slot: int) -> float:
	# Spread nearby items on both sides without throwing them behind a wall.
	var occupied: Array[float] = []
	for other in state.trip_drops:
		if other != slot and belongs_here(loot_pieces[other]):
			occupied.append(world.to_local(loot_pieces[other].global_position).x)
	for step in [1, -1, 2, -2, 3, -3]:
		var x := _reachable_x(player_x + facing * DROP_DISTANCE * step)
		if absf(x - player_x) < DROP_DISTANCE / 2: continue
		if not occupied.any(func(pos): return absf(pos - x) < DROP_DISTANCE - 1.0):
			return x
	return player_x

func register_enemy(room: Street, piece: Piece, id: String) -> void:
	var spec: Dictionary = enemy_specs.get(piece.enemy_id, {})
	var art := piece.get_node_or_null("Art") as Sprite2D
	if spec.is_empty() or not spec.get("enabled", true) or art == null:
		piece.hide()
		return
	var actor := Enemy.new(spec, {"id": id, "x": room.to_local(piece.global_position).x, "facing": piece.initial_facing})
	var sprite := actor.sprite()
	art.texture = preload("res://scripts/content/project_texture.gd").load_texture(sprite.texture)
	if art.texture != null:
		art.hframes = int(sprite.frames)
		art.scale = Vector2(sprite.width * art.hframes, sprite.height) / art.texture.get_size()
		art.position.y = -float(sprite.height) * 0.5
	enemies_by_room[room].append({"piece": piece, "actor": actor, "art": art, "floor": room.to_local(piece.global_position).y})

func tick_enemies(delta: float) -> void:
	var area := active_area()
	var player := area.to_local(current_street.to_global(Vector2(player_x, floor_in_street())))
	for enemy: Dictionary in enemies_by_room[area]:
		var actor: Enemy = enemy.actor
		var piece: Piece = enemy.piece
		if not belongs_here(piece):
			continue
		var warned := actor.alerted
		var jumping := actor.action == "pounce"
		var hit := actor.step(delta, {"row": 0, "x": player.x, "indoors": inside != null,
			"moving": motion.moving, "noise_radius": motion.noise_radius()}, area.walk_range, area.floor_y)
		var pan := (actor.x - player.x) / 440.0
		if not warned and actor.alerted: SoundEvents.play("enemy_alert", pan)
		if not jumping and actor.action == "pounce": SoundEvents.play("enemy_pounce", pan)
		piece.global_position = area.to_global(Vector2(actor.x, enemy.floor))
		var art: Sprite2D = enemy.art
		var sprite := actor.sprite()
		art.frame = int(actor.animation_clock * float(sprite.fps)) % art.hframes
		art.flip_h = (actor.facing < 0.0) != bool(sprite.get("faces_left", true))
		art.position.y = -float(sprite.height) * 0.5 - actor.attack_jump()
		if not hit.is_empty() and state.sheltered_ms < 0:
			state.trip_deadline_ms -= int(float(hit.time_penalty) * 1000.0)
			motion.apply_slow(float(hit.slow_seconds), float(hit.slow_multiplier))
			player_attacked.emit(float(hit.time_penalty))

func find_pieces(node: Node, found: Array[Piece]) -> void:
	for child in node.get_children():
		if child is Street: continue
		if child is Piece:
			if child.kind == Piece.Kind.STATION and not Rail.station_open(child.station_name): continue
			found.append(child)
		find_pieces(child, found)

func piece_key(room: Street, piece: Piece) -> String:
	return piece.stable_id if not piece.stable_id.is_empty() else str(room.get_path_to(piece))

func validate_pairs() -> void:
	for pair_id in passages:
		if passages[pair_id].size() != 2:
			warnings.append("街道连接 %s 应有两端，目前为 %d 端。" % [pair_id, passages[pair_id].size()])
			continue
		for endpoint in passages[pair_id]:
			var other := destination(endpoint[1])
			if other.is_empty():
				warnings.append("街道连接 %s 的目标与另一端不符。" % pair_id)
				continue
			endpoint[1].apply_link_direction(Piece.direction_to_cell(endpoint[0].minimap_cell, other[0].minimap_cell))

func destination(piece: Piece) -> Array:
	var pair: Array = passages.get(piece.pair_id, [])
	if pair.size() != 2:
		return []
	var other: Array = pair[1] if pair[0][1] == piece else pair[0]
	if not piece.other_street_id.is_empty() and piece.other_street_id != other[0].identity():
		return []
	return other

func radiation_blocked(room: Street) -> bool:
	for station in street_stations.get(room, []):
		if state.radiation_blocked(station, state.gear.get("heavy", false)): return true
	return false

func change_street(room: Street, at: Vector2) -> void:
	if radiation_blocked(room): return
	var entered_cell := current_street == null or current_street.minimap_cell != room.minimap_cell
	if is_instance_valid(current_street): current_street.hide()
	if inside != null: inside.show_interior(false)
	restore_outdoor_colors()
	current_street = room
	visited[room.minimap_cell] = true
	inside = null
	room.show()
	place_player(at.x)
	world_hero.reset_pose()
	CELL_NAMES = [[room.display_name]]
	camera_x = camera_bound(player_x)
	camera_y = room.camera_center_y
	camera_width = room.view_width
	refresh_scene()
	if entered_cell: map_cell_entered.emit(room.display_name)
	moved.emit()

func active_area() -> Street:
	return active_garage if active_garage != null else current_street

func street_position(area: Street, point: Vector2) -> Vector2:
	return current_street.to_local(area.to_global(point))

func street_range(area: Street, limits: Vector2) -> Vector2:
	var left := street_position(area, Vector2(limits.x, area.floor_y)).x
	var right := street_position(area, Vector2(limits.y, area.floor_y)).x
	return Vector2(minf(left, right), maxf(left, right))

func floor_in_street() -> float:
	var area := active_area()
	return street_position(area, Vector2(0, area.floor_y)).y

## Outdoor sprite height for the departure street. Interaction and collision use the authored floor.
func player_feet_y() -> float:
	if current_street == departure_street and active_garage == null and inside == null:
		return departure_walk_y
	return floor_in_street()

func place_player(x: float) -> void:
	var area := active_area()
	var limits := street_range(area, area.walk_range)
	player_x = unblocked_arrival(clampf(x, limits.x, limits.y))

func _process(delta: float) -> void:
	if state == null or not state.trip_active or not is_instance_valid(current_street): return
	var blocked := inspecting_vehicle or interacting_npc or inspecting_container or inspecting_pack or get_viewport().gui_is_dragging()
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var axis := 0.0 if blocked else float(right) - float(left)
	move_horizontal(axis, delta, not blocked and Input.is_physical_key_pressed(KEY_SHIFT))
	if not blocked:
		tick_enemies(delta)
	var area := active_area()
	var excess := player_x - camera_x
	var weight := 1.0 - exp(-area.camera_response * delta)
	if area.camera_ease != null:
		weight = 1.0 - exp(-area.camera_response * delta * maxf(0.05, area.camera_ease.sample(clampf(absf(excess) / maxf(1.0, area.view_width / 2.0), 0, 1))))
	if not area.center_player_horizontally:
		var wanted := camera_bound(camera_x + signf(excess) * maxf(0, absf(excess) - area.camera_dead_zone))
		camera_x = lerpf(camera_x, wanted, weight)
	camera_y = lerpf(camera_y, street_position(area, Vector2(0, area.camera_center_y)).y, weight)
	camera_width = lerpf(camera_width, area.view_width, weight)
	refresh_scene()
	motion_updated.emit(motion.stamina, motion.running, motion.slow_remaining)

func move_horizontal(axis: float, delta: float, sprint: bool = false) -> void:
	if not is_instance_valid(current_street): return
	var velocity := motion.step(delta, axis, sprint, world_hero.walk_speed, world_hero.run_speed)
	var target := _reachable_x(player_x + velocity * delta)
	motion.moving = not is_equal_approx(player_x, target)
	player_x = target
	if not is_zero_approx(axis): facing = signf(axis)
	world_hero.advance_motion(delta, motion.moving, motion.running)
	update_footsteps()
	if motion.moving: moved.emit()

func _reachable_x(wanted: float) -> float:
	var area := active_area()
	var limits := street_range(area, area.walk_range)
	if inside != null:
		limits = inside.interior_walk + Vector2.ONE * inside.arrival(current_street, ".").x
	var target := clampf(wanted, limits.x, limits.y)
	for bounds in barrier_bounds():
		if target > player_x and player_x <= bounds.x and target > bounds.x:
			target = bounds.x
		elif target < player_x and player_x >= bounds.y and target < bounds.y:
			target = bounds.y
	return target

func barrier_bounds() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var floor_y := floor_in_street()
	for piece: Piece in room_pieces[active_area()]:
		if not belongs_here(piece): continue
		var bound := piece.area_bounds(current_street, "Body/Shape")
		if bound.has_area() and bound.position.y < floor_y and bound.end.y > floor_y - 85:
			result.append(Vector2(bound.position.x - 8, bound.end.x + 8))
	return result

func unblocked_arrival(at: float) -> float:
	for bounds in barrier_bounds():
		if at > bounds.x and at < bounds.y:
			at = bounds.x if at - bounds.x < bounds.y - at else bounds.y
	return at

func camera_bound(x: float) -> float:
	var area := active_area()
	var limits := street_range(area, area.camera_limits)
	var half := area.view_width / 2.0
	return (limits.x + limits.y) / 2.0 if limits.y - limits.x < half * 2.0 else clampf(x, limits.x + half, limits.y - half)

func refresh_scene() -> void:
	if not is_instance_valid(current_street) or not is_instance_valid(world_hero): return
	if active_area().center_player_horizontally:
		camera_x = camera_bound(player_x)
	var zoom := maxf(0.01, size.x / camera_width)
	world.scale = Vector2.ONE * zoom
	world.position = size / 2.0 - Vector2(camera_x, camera_y) * zoom
	apply_parallax(current_street)
	if active_garage != null: apply_parallax(active_garage)
	world_hero.place(Vector2(player_x, player_feet_y()), facing)
	for slot in range(loot_pieces.size()):
		var piece: Piece = loot_pieces[slot]
		if piece.kind == Piece.Kind.PICKUP:
			piece.visible = not state.ground_kind(slot).is_empty() and belongs_here(piece)
	refresh_outlines()
	update_lighting()
	auto_manage_flashlight()

func dim_outdoors(node: Node, interior: Node) -> void:
	if node == interior:
		return
	var item := node as CanvasItem
	if item != null:
		var color := item.self_modulate
		outdoor_colors[item] = color
		item.self_modulate = Color(color.r * OUTDOOR_BRIGHTNESS, color.g * OUTDOOR_BRIGHTNESS,
			color.b * OUTDOOR_BRIGHTNESS, color.a)
	for child in node.get_children():
		dim_outdoors(child, interior)

func restore_outdoor_colors() -> void:
	for item: CanvasItem in outdoor_colors:
		if is_instance_valid(item):
			var color: Color = outdoor_colors[item]
			color.a = item.self_modulate.a
			item.self_modulate = color
	outdoor_colors.clear()

func apply_parallax(area: Street) -> void:
	var local_x := area.to_local(current_street.to_global(Vector2(camera_x, camera_y))).x
	set_parallax_layer(area, "Rear", local_x, area.rear_scroll, area.rear_offset)
	set_parallax_layer(area, "Middle", local_x, area.middle_scroll, area.middle_offset)
	set_parallax_layer(area, "Front", local_x, area.front_scroll, area.front_offset)

func set_parallax_layer(area: Street, layer_name: String, x: float, scroll: float, offset: Vector2) -> void:
	var layer := area.get_node_or_null(layer_name) as Node2D
	if layer != null:
		layer.position = offset + Vector2((x - area.camera_limits.x) * (1.0 - scroll), 0.0)

func belongs_here(piece: Node) -> bool:
	if inside != null:
		return inside.get_node("Interior").is_ancestor_of(piece)
	var area := active_area()
	var ancestor := piece.get_parent()
	while ancestor != area and ancestor != null:
		if ancestor is Street or (ancestor is Piece and ancestor.kind == Piece.Kind.BUILDING): return false
		ancestor = ancestor.get_parent()
	return ancestor == area

func can_take(slot: int) -> bool:
	return slot >= 0 and slot < loot_pieces.size() and in_reach(loot_pieces[slot])

func in_reach(piece: Piece) -> bool:
	if not is_instance_valid(current_street) or not piece.is_visible_in_tree() or not belongs_here(piece):
		return false
	var zone := piece.get_node_or_null("Interaction/Shape") as CollisionShape2D
	var body := world_hero.interaction_shape
	if zone == null or zone.disabled or zone.shape == null or body.disabled or body.shape == null:
		return false
	var feet := world_hero.transform
	feet.origin = Vector2(player_x, floor_in_street())
	var to_street := current_street.global_transform.affine_inverse()
	var body_transform := world_hero.global_transform.affine_inverse() * body.global_transform
	return body.shape.collide(to_street * world.global_transform * feet * body_transform, zone.shape, to_street * zone.global_transform)

func interactions_blocked() -> bool:
	return not is_instance_valid(current_street) or not state.trip_active or interacting_npc or inspecting_pack or inspecting_container or inspecting_vehicle or get_viewport().gui_is_dragging()

func refresh_outlines() -> void:
	var current: Array[Piece] = []
	if not interactions_blocked():
		for piece: Piece in room_pieces[active_area()]:
			if not in_reach(piece):
				continue
			match piece.kind:
				Piece.Kind.LINK:
					if destination(piece).is_empty(): continue
				Piece.Kind.GARAGE_ENTRY:
					if not garage_entries.has(piece): continue
				Piece.Kind.GARAGE_EXIT:
					if active_garage == null: continue
				Piece.Kind.INTERIOR_EXIT:
					if inside == null: continue
				Piece.Kind.NPC:
					if piece.character_id == "momo" or not characters.has(piece.character_id): continue
				Piece.Kind.CABINET:
					if not piece.required_flag.is_empty() and not state.has_story(piece.required_flag): continue
				Piece.Kind.STATION, Piece.Kind.BUILDING, Piece.Kind.VEHICLE: pass
				_: continue
			current.append(piece)
			piece.set_interaction_highlighted(true)
	for piece in outlined_pieces:
		if not current.has(piece):
			piece.set_interaction_highlighted(false)
	outlined_pieces = current

func zone_key(marker: Node2D) -> String:
	var room := active_area()
	var key: String = marker.stable_id if not marker.stable_id.is_empty() else str(room.get_path_to(marker))
	return "zone/" + str(room_keys[room]) + "/" + key

func on_surface_pickup(slot: int, kind: String) -> void:
	if not is_inside_tree() or slot < 0 or slot >= loot_pieces.size(): return
	var piece: Piece = loot_pieces[slot]
	if not belongs_here(piece): return
	for marker in get_tree().get_nodes_in_group("metro_story_zones"):
		if marker.trigger_mode != marker.Mode.PICKUP or story_distance(marker) == INF: continue
		if not marker.pickup_kind.is_empty() and marker.pickup_kind != kind: continue
		if absf(marker.to_local(piece.global_position).x) <= marker.radius:
			zone_requested.emit(marker)

func story_distance(marker: Node2D) -> float:
	if not is_instance_valid(current_street) or not marker.is_visible_in_tree() or not belongs_here(marker):
		return INF
	return absf(marker.to_local(current_street.to_global(Vector2(player_x, floor_in_street()))).x)

func interaction() -> Dictionary:
	if interactions_blocked(): return {}
	var result := {}
	var distance := INF
	for piece: Piece in room_pieces[active_area()]:
		if not in_reach(piece): continue
		var caption := piece.label_text()
		var prompt := ""
		match piece.kind:
			Piece.Kind.LINK:
				var other := destination(piece)
				caption = "前往 " + other[0].display_name if not other.is_empty() else "出口尚未连接"
				if not other.is_empty() and not piece.link_prompt.is_empty():
					caption = piece.link_prompt
				if not other.is_empty() and radiation_blocked(other[0]):
					prompt = "%s · %s" % [other[0].display_name, state.HIGH_RADIATION_NOTICE]
			Piece.Kind.STATION: caption = "从 %s 撤离" % piece.station_name
			Piece.Kind.BUILDING: caption = "进入 " + caption
			Piece.Kind.PICKUP:
				if state.ground_kind(loot_slots[piece]).is_empty(): continue
				caption = "拾取 " + state.item_name(piece.item_kind)
				if piece.item_kind == state.Recovery.DRUG and state.story.get("enabled", false) and not state.has_story("done/J06") and not state.trip_drops.has(loot_slots[piece]):
					caption = "检查转运箱"
			Piece.Kind.VEHICLE: caption = "检查汽车"
			Piece.Kind.CABINET:
				if not piece.required_flag.is_empty() and not state.has_story(piece.required_flag): continue
				caption = "打开 " + caption
			Piece.Kind.NPC:
				if not characters.has(piece.character_id): continue
				# The child already has a separate name tag above her head.
				if piece.character_id != "momo":
					caption = "交谈 · " + str(characters[piece.character_id].name)
			Piece.Kind.GARAGE_ENTRY:
				if not garage_entries.has(piece): caption = "地库入口尚未连接"
			Piece.Kind.GARAGE_EXIT, Piece.Kind.INTERIOR_EXIT: pass
			_: continue
		var proximity := absf(player_x - piece.area_bounds(current_street, "Interaction/Shape").get_center().x)
		# Prefer a freshly dropped item at our feet over the nearby door or station.
		if piece.kind == Piece.Kind.PICKUP and state.trip_drops.has(loot_slots[piece]) and proximity <= DROP_DISTANCE + 1.0:
			proximity -= DROP_DISTANCE + 2.0
		if proximity < distance:
			distance = proximity
			result = {"piece": piece, "caption": caption}
			if not prompt.is_empty(): result.prompt = prompt
			if piece.kind == Piece.Kind.NPC and piece.character_id == "momo":
				result.prompt = "[E] " + caption
	if result.is_empty() and story_available.is_valid():
		for marker in get_tree().get_nodes_in_group("metro_story_zones"):
			if not marker.require_interact: continue
			var proximity := story_distance(marker)
			if proximity <= marker.radius and proximity < distance and story_available.call(marker):
				distance = proximity
				result = {"story_event": marker.event_name, "zone": marker, "caption": marker.interaction_caption}
	return result

func interact() -> void:
	var selected := interaction()
	if selected.is_empty(): return
	if selected.has("story_event"):
		zone_requested.emit(selected.zone)
		moved.emit()
		return
	var piece: Piece = selected.piece
	match piece.kind:
		Piece.Kind.LINK:
			var other := destination(piece)
			if not other.is_empty():
				if radiation_blocked(other[0]): return
				SoundEvents.play("street_transition")
				change_street(other[0], other[1].arrival(other[0]))
		Piece.Kind.STATION:
			station_confirmation_requested.emit(piece.station_name, piece.station_message, piece.station_picture)
		Piece.Kind.PICKUP: pickup_requested.emit(loot_slots[piece])
		Piece.Kind.VEHICLE: vehicle_requested.emit(vehicle_key(piece))
		Piece.Kind.CABINET: cabinet_requested.emit(cabinet_ids[piece])
		Piece.Kind.NPC: npc_requested.emit(piece.character_id)
		Piece.Kind.BUILDING:
			inside = piece
			SoundEvents.play("door_building")
			inside.show_interior(true)
			dim_outdoors(current_street, inside.get_node("Interior"))
			var backdrop := get_node_or_null("../../Background") as ColorRect
			if backdrop != null: dim_outdoors(backdrop, null)
			player_x = inside.arrival(current_street).x
		Piece.Kind.INTERIOR_EXIT:
			player_x = inside.arrival(current_street, "Outside").x
			inside.show_interior(false)
			inside = null
			SoundEvents.play("door_building")
			restore_outdoor_colors()
		Piece.Kind.GARAGE_ENTRY:
			var garage: Street = garage_entries.get(piece)
			if garage != null:
				entered_garage = piece
				active_garage = garage
				SoundEvents.play("garage_door")
				state.enter_trip_shelter()
				place_player(street_position(garage, garage.spawn()).x)
		Piece.Kind.GARAGE_EXIT:
			if active_garage != null:
				var landing := entered_garage.arrival(current_street)
				var exit_marker := piece.get_node_or_null(piece.exit_landing) as Marker2D
				if exit_marker != null and current_street.is_ancestor_of(exit_marker):
					landing = current_street.to_local(exit_marker.global_position)
				set_garage_child_visible(false)
				active_garage = null
				SoundEvents.play("garage_door")
				entered_garage = null
				state.leave_trip_shelter()
				place_player(landing.x)
	refresh_scene()
	SoundEvents.zone("amb_garage" if active_garage != null else "amb_interior" if inside != null else "amb_street")
	moved.emit()

func vehicle_key(piece: Piece) -> String:
	return vehicle_ids.get(piece, "")

func nearby_vehicle() -> String:
	var nearest := ""
	var distance := INF
	for piece: Piece in room_pieces.get(active_area(), []):
		if piece.kind != Piece.Kind.VEHICLE or not in_reach(piece): continue
		var dx := absf(player_x - piece.area_bounds(current_street, "Interaction/Shape").get_center().x)
		if dx < distance:
			distance = dx
			nearest = vehicle_key(piece)
	return nearest

func cell() -> Vector2i:
	return Vector2i.ZERO

func active_building() -> Dictionary:
	return {"name": inside.label_text()} if inside != null else {}

func is_bright() -> bool:
	if active_garage != null: return false
	return not is_instance_valid(current_street) or (inside.room_light if inside != null else active_area().daylight)

func update_lighting() -> void:
	if not is_instance_valid(shade): return
	var rig := current_street.get_node_or_null("街景光照") as StreetLighting
	if rig != null:
		rig.update_exploration(state.weather(), world_hero, inside, active_garage)
	shade.visible = not is_bright()
	if not shade.visible: return
	shade.size = size
	lighting.set_shader_parameter("interior_size", shade.size)
	lighting.set_shader_parameter("lamp_position", shade.get_global_transform_with_canvas().affine_inverse() * world_hero.get_global_transform_with_canvas().origin + Vector2(16.0 * facing, -72.0) * world.scale)
	lighting.set_shader_parameter("facing", facing)
	lighting.set_shader_parameter("lamp_on", state.flashlight_on)
	lighting.set_shader_parameter("ambient_light", garage_ambient_light if active_garage != null else 0.42)

func update_interaction_visuals() -> void:
	refresh_scene()
	moved.emit()

func has_visual_target(_target: Dictionary) -> bool:
	return false

func minimap_window() -> Dictionary:
	if not is_instance_valid(current_street): return {"cells": {}, "links": []}
	var center := current_street.minimap_cell
	var cells := {}
	for point in map_positions:
		var local: Vector2i = point - center
		cells[local] = {"current": local == Vector2i.ZERO, "visited": visited.has(point), "station": station_cells.has(point)}
	var links := []
	for pair in passages.values():
		if pair.size() != 2 or destination(pair[0][1]).is_empty() or destination(pair[1][1]).is_empty(): continue
		var from: Vector2i = pair[0][0].minimap_cell - center
		var to: Vector2i = pair[1][0].minimap_cell - center
		if cells.has(from) and cells.has(to): links.append([from, to])
	return {"cells": cells, "links": links}

func _draw() -> void:
	pass

func auto_manage_flashlight() -> bool:
	if state != null and state.flashlight_on and is_bright():
		state.flashlight_on = false
		lighting_changed.emit()
		return true
	return false

func update_footsteps() -> void:
	if not is_instance_valid(footstep_audio): return
	var mode := ("run" if motion.running else "walk") if motion.moving else ""
	if mode == footstep_mode: return
	footstep_mode = mode
	footstep_audio.stop()
	if not mode.is_empty():
		footstep_audio.stream = footstep_streams[mode]
		footstep_audio.volume_db = STEP_BANK[STEP_IDS[mode]].db
		footstep_audio.play()
