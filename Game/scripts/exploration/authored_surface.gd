extends Control

signal pickup_requested(slot: int)
signal vehicle_requested(vehicle_id: String)
signal npc_requested(id: String)
signal cabinet_requested(id: String)
signal lighting_changed
signal motion_updated(stamina: float, running: bool, slowed: float)
signal player_attacked(seconds: float)
signal moved

const InteriorLight = preload("res://assets/shaders/surface_light.gdshader")
const Motion = preload("res://scripts/exploration/player_motion.gd")
const Enemy = preload("res://scripts/exploration/enemy.gd")
const Content = preload("res://scripts/content/content_registry.gd")
const Rail = preload("res://scripts/cabin_map.gd")

var motion := Motion.new()
var enemies: Array = []
var LOOT: Array = []
var station_nodes: Dictionary = {}
var state
var font: Font
var interacting_npc := false
var player_x := 0.0
var facing := 1.0
var visited: Dictionary = {}
var shade: ColorRect
var lighting: ShaderMaterial
var inspecting_vehicle := false
var inspecting_container := false
var inspecting_pack := false
var footstep_mode := ""
var footstep_streams: Dictionary = {}
var footstep_audio: AudioStreamPlayer
## Adapts authored Godot rooms to the existing Home and expedition state.

signal station_confirmation_requested(station: String, message: String, picture: Texture2D)

const Street = preload("res://scripts/exploration/street_map.gd")
const Piece = preload("res://scripts/exploration/street_piece.gd")
const District = preload("res://scripts/exploration/street_district.gd")
const LootTable = preload("res://scripts/exploration/loot_table.gd")
const Customers = preload("res://scripts/commerce/customer_catalog.gd")
const Highlight = preload("res://scenes/items/highlightable_item.tscn")
const POSTAL_COLLECTION_SLOTS := {
	"street_postal/service": [0, 9], "street_postal/dorm": [1, 2],
	"street_postal/garage/garage/repair": [7], "street_postal/road_water": [10],
	"street_siping_road/office": [3], "street_siping_road/shop": [4],
	"street_siping_road/garage/garage/tower": [6],
	"street_hailun_road/school": [5], "street_hailun_road/campus_shop": [8],
}
const POSTAL_VEHICLE_IDS := ["dorm_sedan", "repair_sedan", "office_sedan", "campus_sedan"]
@export var district: District

var rooms: Dictionary = {}
var passages: Dictionary = {}
var map_positions: Dictionary = {}
var garage_entries: Dictionary = {}
var room_keys: Dictionary = {}
var loot_slots: Dictionary = {}
var loot_pieces: Array[Piece] = []
var loot_paths: Dictionary = {}
var enemy_placements: Dictionary = {}
var enemy_definitions: Dictionary = {}
var characters: Dictionary = {}
var current_street: Street
var inside: Piece
var active_garage: Street
var entered_garage: Piece
var camera_x := 0.0
var camera_y := 0.0
var camera_width := 1.0
var room_pieces: Dictionary = {}
var warnings: PackedStringArray = []
var interaction_outline: Control
var interaction_outline_texture: Texture2D
var interaction_border: Line2D
@onready var world: Node2D = $AuthoredRooms
@onready var world_hero: Sprite2D = $AuthoredRooms/Explorer

func setup(owner_state: RefCounted, ui_font: Font) -> void:
	state = owner_state
	font = ui_font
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
	state.trip_loot_collection_slots.clear()
	for definition: Dictionary in Content.read_json("res://content/enemies.json").get("enemies", []):
		if definition.get("enabled", true):
			enemy_definitions[definition.id] = definition
	Customers.reload()
	for customer: Dictionary in Customers.ENTRIES:
		if customer.get("enabled", true):
			characters[customer.id] = customer
	for scene in district.streets:
		if scene != null:
			register_street(scene)
	if rooms.is_empty():
		push_error("The street district must contain at least one valid street.")
		return
	validate_pairs()
	setup_footsteps()
	var start: Street = rooms.values()[0]
	var at := start.spawn()
	for street: Street in rooms.values():
		for piece: Piece in room_pieces[street]:
			if piece.kind == Piece.Kind.STATION and piece.station_name == state.station:
				start = street
				at = piece.arrival(street)
				break
	change_street(start, at)
	for warning in warnings:
		push_warning(warning)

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
		if piece.kind == Piece.Kind.STATION and Rail.STATIONS.has(piece.station_name):
			station_nodes[piece.station_name] = piece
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
				register_area(garage, id + "/garage/" + garage_id)

func register_area(room: Street, key: String) -> void:
	room_keys[room] = key
	var found: Array[Piece] = []
	find_pieces(room, found)
	room_pieces[room] = found
	for piece in found:
		var id := key + "/" + piece_key(room, piece)
		match piece.kind:
			Piece.Kind.PICKUP, Piece.Kind.CABINET: register_loot(piece, id)
			Piece.Kind.ENEMY: register_enemy(room, piece, id)
			Piece.Kind.NPC:
				if not characters.has(piece.customer_id):
					piece.hide()
				else:
					var art := piece.get_node_or_null("Art") as Sprite2D
					if art != null and art.texture == null:
						art.texture = Customers.load_texture(characters[piece.customer_id].texture)

func register_loot(piece: Piece, id: String) -> void:
	var cabinet := piece.kind == Piece.Kind.CABINET
	var choices: Array = []
	for item in piece.loot_weights:
		choices.append({"kind": item, "weight": piece.loot_weights[item]})
	if choices.is_empty() and not cabinet:
		choices.append({"kind": piece.item_kind, "weight": 1.0})
	var slots: Array[int] = []
	var previous_slots: Array = POSTAL_COLLECTION_SLOTS.get(id, [])
	var collection_key := "street-loot/" + id
	var path := piece.get_node_or_null("DropPath") as Path2D
	var art := piece.get_node_or_null("Art") as Sprite2D
	for roll in range(piece.loot_rolls):
		var slot := LOOT.size()
		slots.append(slot)
		loot_pieces.append(piece)
		var point := {"spawn_id": id, "chance": piece.spawn_chance, "choices": choices, "roll": roll}
		if cabinet:
			point.cabinet = id
		LOOT.append(point)
		var previous: int = previous_slots[roll] if roll < previous_slots.size() else -1
		state.trip_loot_keys.append("邮电新村" if previous >= 0 else collection_key)
		state.trip_loot_collection_slots.append(previous if previous >= 0 else roll)
		var already_taken: bool = previous >= 0 and roll in state.collected.get(collection_key, [])
		var roll_location := id
		var roll_point := point
		if previous >= 0:
			roll_location = "邮电新村"
			var old_id := "%s/legacy_%d" % [piece.stable_id, previous] if cabinet else "outdoor/street_water"
			roll_point = point.merged({"spawn_id": old_id, "roll": 0}, true)
		state.trip_loot.append("" if already_taken else LootTable.roll(state, roll_point, roll_location, slot))
		if not cabinet and path != null and path.curve != null and path.curve.point_count >= 2:
			var offset := path.transform * path.curve.sample_baked(path.curve.get_baked_length() * state.station_roll(id, "drop/%d" % roll, 10000) / 10000.0)
			var drop: Sprite2D
			if art != null:
				drop = art.duplicate() as Sprite2D
				drop.position += offset
				piece.add_child(drop)
			loot_paths[slot] = {"offset": offset, "art": drop}
	if not cabinet and art != null and loot_paths.has(slots.front()):
		art.hide()
	loot_slots[piece] = slots

func register_enemy(room: Street, piece: Piece, id: String) -> void:
	if not enemy_definitions.has(piece.enemy_id):
		piece.hide()
		return
	var art := piece.get_node_or_null("Art") as Sprite2D
	var origin := piece.arrival(room, ".").x
	var enemy := Enemy.new(enemy_definitions[piece.enemy_id], {"id": id, "x": origin, "facing": piece.initial_facing})
	if art != null and art.texture == null:
		var sprite := enemy.sprite()
		art.texture = Customers.load_texture(sprite.get("texture", ""))
		art.hframes = maxi(1, int(sprite.get("frames", 1)))
	var hitbox := piece.area_bounds(room, "Hitbox/Shape")
	enemy.hitbox_enabled = hitbox.has_area()
	if hitbox.has_area():
		enemy.sprite()["collision_width"] = hitbox.size.x
		enemy.sprite()["collision_height"] = hitbox.size.y
		enemy.hitbox_offset = hitbox.get_center() - Vector2(origin, room.floor_y - hitbox.size.y / 2.0)
	enemies.append(enemy)
	enemy_placements[enemy] = {"room": room, "piece": piece, "origin": origin}
	piece.attach_enemy(enemy, font)

func find_pieces(node: Node, found: Array[Piece]) -> void:
	for child in node.get_children():
		if child is Street: continue
		if child is Piece:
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
			if destination(endpoint[1]).is_empty():
				warnings.append("街道连接 %s 的目标与另一端不符。" % pair_id)

func destination(piece: Piece) -> Array:
	var pair: Array = passages.get(piece.pair_id, [])
	if pair.size() != 2:
		return []
	var other: Array = pair[1] if pair[0][1] == piece else pair[0]
	if not piece.other_street_id.is_empty() and piece.other_street_id != other[0].identity():
		return []
	return other

func change_street(room: Street, at: Vector2) -> void:
	if is_instance_valid(current_street): current_street.hide()
	current_street = room
	visited[room.minimap_cell] = true
	inside = null
	room.show()
	place_player(at.x)
	camera_x = camera_bound(player_x)
	camera_y = room.camera_center_y
	camera_width = room.view_width
	refresh_scene()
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
	update_enemies(delta)
	var area := active_area()
	var excess := player_x - camera_x
	var wanted := camera_bound(camera_x + signf(excess) * maxf(0, absf(excess) - area.camera_dead_zone))
	var weight := 1.0 - exp(-area.camera_response * delta)
	if area.camera_ease != null:
		weight = 1.0 - exp(-area.camera_response * delta * maxf(0.05, area.camera_ease.sample(clampf(absf(excess) / maxf(1.0, area.view_width / 2.0), 0, 1))))
	camera_x = lerpf(camera_x, wanted, weight)
	camera_y = lerpf(camera_y, street_position(area, Vector2(0, area.camera_center_y)).y, weight)
	camera_width = lerpf(camera_width, area.view_width, weight)
	refresh_scene()
	motion_updated.emit(motion.stamina, motion.running, motion.slow_remaining)

func update_enemies(delta: float) -> void:
	var area := active_area()
	var limits := area.walk_range
	var bounds := barrier_bounds()
	if inside != null:
		limits = inside.interior_walk + Vector2.ONE * inside.arrival(area, ".").x
	var player := area.to_local(current_street.to_global(Vector2(player_x, floor_in_street())))
	var perception := {"row": 0, "x": player.x, "indoors": false, "moving": motion.moving, "noise_radius": motion.noise_radius()}
	for enemy in enemies:
		var placement: Dictionary = enemy_placements[enemy]
		if placement.room != area or not belongs_here(placement.piece): continue
		var patrol := limits
		for barrier in bounds:
			var left := area.to_local(current_street.to_global(Vector2(barrier.x + 8.0, 0))).x
			var right := area.to_local(current_street.to_global(Vector2(barrier.y - 8.0, 0))).x
			if enemy.x <= (left + right) / 2.0: patrol.y = minf(patrol.y, left)
			else: patrol.x = maxf(patrol.x, right)
		var hit: Dictionary = enemy.step(delta, perception, patrol, area.floor_y)
		var piece: Piece = placement.piece
		var world_delta := area.to_global(Vector2(enemy.x - placement.origin, 0)) - area.global_position
		piece.update_enemy_art(enemy, piece.to_local(piece.global_position + world_delta).x)
		if not hit.is_empty(): apply_enemy_hit(hit)

func move_horizontal(axis: float, delta: float, sprint: bool = false) -> void:
	if not is_instance_valid(current_street): return
	var velocity := motion.step(delta, axis, sprint)
	var area := active_area()
	var limits := street_range(area, area.walk_range)
	if inside != null:
		limits = inside.interior_walk + Vector2.ONE * inside.arrival(current_street, ".").x
	var target := clampf(player_x + velocity * delta * 1.65, limits.x, limits.y)
	for bounds in barrier_bounds():
		if target > player_x and player_x <= bounds.x and target > bounds.x:
			target = bounds.x
		elif target < player_x and player_x >= bounds.y and target < bounds.y:
			target = bounds.y
	motion.moving = not is_equal_approx(player_x, target)
	player_x = target
	if not is_zero_approx(axis): facing = signf(axis)
	update_footsteps()
	if motion.moving: moved.emit()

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
	var zoom := maxf(0.01, size.x / camera_width)
	world.scale = Vector2.ONE * zoom
	world.position = size / 2.0 - Vector2(camera_x, camera_y) * zoom
	apply_parallax(current_street)
	if active_garage != null: apply_parallax(active_garage)
	world_hero.position = Vector2(player_x, floor_in_street())
	world_hero.flip_h = facing < 0
	for piece: Piece in room_pieces[active_area()]:
		if piece.kind != Piece.Kind.PICKUP: continue
		var slots: Array = loot_slots[piece]
		if loot_paths.has(slots.front()):
			for slot in slots:
				var drop: Sprite2D = loot_paths[slot].art
				if drop != null:
					drop.visible = not state.ground_kind(slot).is_empty()
		else:
			piece.visible = slots.any(func(slot): return not state.ground_kind(slot).is_empty())
	update_lighting()
	update_interaction_highlight()
	auto_manage_flashlight()

func update_interaction_highlight() -> void:
	var target := interaction()
	if target.is_empty():
		if is_instance_valid(interaction_outline): interaction_outline.hide()
		if is_instance_valid(interaction_border): interaction_border.hide()
		return
	var piece: Piece = target.piece
	var art: Sprite2D
	if loot_paths.has(target.slot):
		art = loot_paths[target.slot].art
	else:
		var art_path := "Exterior/门" if piece.kind == Piece.Kind.BUILDING else "Art"
		art = piece.get_node_or_null(art_path) as Sprite2D
	if art == null or art.texture == null or not art.is_visible_in_tree():
		if is_instance_valid(interaction_outline): interaction_outline.hide()
		show_interaction_border(piece, target.slot)
		return
	if is_instance_valid(interaction_border): interaction_border.hide()
	if not is_instance_valid(interaction_outline):
		interaction_outline = Highlight.instantiate()
		interaction_outline.automatic_hover = false
		interaction_outline.show_function_label = false
		interaction_outline.mouse_filter = MOUSE_FILTER_IGNORE
		interaction_outline.focus_mode = FOCUS_NONE
		# Like the shared furniture visual, draw at the same depth as its parent.
		art.add_child(interaction_outline)
		interaction_outline_texture = null
	if interaction_outline.get_parent() != art:
		interaction_outline.reparent(art, false)
	if interaction_outline_texture != art.texture:
		interaction_outline.set_item(art.texture, "")
		interaction_outline.visual.material.set_shader_parameter("outline_only", true)
		interaction_outline_texture = art.texture
		interaction_outline.set_highlighted(true)
	var rect := art.get_rect().grow(2.0)
	interaction_outline.position = rect.position
	interaction_outline.size = rect.size
	interaction_outline.pivot_offset = rect.size / 2.0
	interaction_outline.scale = Vector2(-1 if art.flip_h else 1, -1 if art.flip_v else 1)
	interaction_outline.show()

func show_interaction_border(piece: Piece, slot: int) -> void:
	if not is_instance_valid(interaction_border):
		interaction_border = Line2D.new()
		interaction_border.closed = true
		interaction_border.width = 3.0
		interaction_border.antialiased = true
		piece.add_child(interaction_border)
	elif interaction_border.get_parent() != piece:
		interaction_border.reparent(piece, false)
	var rect := interaction_bounds(piece, slot)
	var to_piece := piece.global_transform.affine_inverse() * current_street.global_transform
	interaction_border.points = to_piece * PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])
	interaction_border.show()

func apply_parallax(area: Street) -> void:
	var local_x := area.to_local(current_street.to_global(Vector2(camera_x, camera_y))).x
	set_parallax_layer(area, "Rear", local_x, area.rear_scroll, area.rear_offset)
	set_parallax_layer(area, "Middle", local_x, area.middle_scroll, area.middle_offset)
	set_parallax_layer(area, "Front", local_x, area.front_scroll, area.front_offset)

func set_parallax_layer(area: Street, layer_name: String, x: float, scroll: float, offset: Vector2) -> void:
	var layer := area.get_node_or_null(layer_name) as Node2D
	if layer != null:
		layer.position = offset + Vector2((x - area.camera_limits.x) * (1.0 - scroll), 0.0)

func belongs_here(piece: Piece) -> bool:
	if inside != null:
		return inside.get_node("Interior").is_ancestor_of(piece)
	var area := active_area()
	var ancestor := piece.get_parent()
	while ancestor != area and ancestor != null:
		if ancestor is Street or (ancestor is Piece and ancestor.kind == Piece.Kind.BUILDING): return false
		ancestor = ancestor.get_parent()
	return ancestor == area

func can_take(slot: int) -> bool:
	return slot >= 0 and slot < loot_pieces.size() and in_reach(loot_pieces[slot], slot)

func in_reach(piece: Piece, slot: int = -1) -> bool:
	return is_instance_valid(current_street) and piece.is_visible_in_tree() and belongs_here(piece) and interaction_bounds(piece, slot).has_point(Vector2(player_x, floor_in_street() - 45.0))

func interaction_bounds(piece: Piece, slot: int = -1) -> Rect2:
	var rect := piece.area_bounds(current_street, "Interaction/Shape")
	if loot_paths.has(slot):
		var offset: Vector2 = loot_paths[slot].offset
		rect.position += current_street.to_local(piece.to_global(offset)) - current_street.to_local(piece.global_position)
	return rect

func available_pickup(piece: Piece) -> int:
	for slot: int in loot_slots[piece]:
		if not state.ground_kind(slot).is_empty() and can_take(slot):
			return slot
	return -1

func interaction() -> Dictionary:
	if not is_instance_valid(current_street) or interacting_npc or inspecting_pack or inspecting_container or inspecting_vehicle: return {}
	var result := {}
	var distance := INF
	for piece: Piece in room_pieces[active_area()]:
		var slot := available_pickup(piece) if piece.kind == Piece.Kind.PICKUP else -1
		if piece.kind == Piece.Kind.PICKUP and slot < 0 or not in_reach(piece, slot): continue
		var caption := piece.label_text()
		match piece.kind:
			Piece.Kind.LINK:
				var other := destination(piece)
				caption = "出口尚未连接"
				if not other.is_empty():
					caption = piece.link_prompt.strip_edges() if not piece.link_prompt.strip_edges().is_empty() else Piece.destination_label(other[0].display_name)
			Piece.Kind.STATION: caption = "从 %s 撤离" % piece.station_name
			Piece.Kind.BUILDING: caption = "进入 " + caption
			Piece.Kind.PICKUP:
				caption = "拾取 " + state.item_name(state.ground_kind(slot))
			Piece.Kind.CABINET: caption = "打开 " + caption
			Piece.Kind.NPC:
				if not characters.has(piece.customer_id): continue
				caption = "交谈 · " + characters[piece.customer_id].name
			Piece.Kind.VEHICLE: caption = "检查汽车"
			Piece.Kind.GARAGE_ENTRY:
				if not garage_entries.has(piece): caption = "地库入口尚未连接"
			Piece.Kind.GARAGE_EXIT, Piece.Kind.INTERIOR_EXIT: pass
			_: continue
		var proximity := absf(player_x - interaction_bounds(piece, slot).get_center().x)
		if proximity < distance:
			distance = proximity
			result = {"piece": piece, "caption": caption, "slot": slot}
	return result

func interact() -> void:
	var selected := interaction()
	if selected.is_empty(): return
	var piece: Piece = selected.piece
	match piece.kind:
		Piece.Kind.LINK:
			var other := destination(piece)
			if not other.is_empty(): change_street(other[0], other[1].arrival(other[0]))
		Piece.Kind.STATION:
			station_confirmation_requested.emit(piece.station_name, piece.station_message, piece.station_picture)
		Piece.Kind.PICKUP: pickup_requested.emit(selected.slot)
		Piece.Kind.CABINET: cabinet_requested.emit(LOOT[loot_slots[piece][0]].cabinet)
		Piece.Kind.NPC: npc_requested.emit(piece.customer_id)
		Piece.Kind.VEHICLE: vehicle_requested.emit(vehicle_key(piece))
		Piece.Kind.BUILDING:
			inside = piece
			inside.show_interior(true)
			player_x = inside.arrival(current_street).x
		Piece.Kind.INTERIOR_EXIT:
			player_x = inside.arrival(current_street, "Outside").x
			inside.show_interior(false)
			inside = null
		Piece.Kind.GARAGE_ENTRY:
			var garage: Street = garage_entries.get(piece)
			if garage != null:
				entered_garage = piece
				active_garage = garage
				state.enter_trip_shelter()
				place_player(street_position(garage, garage.spawn()).x)
		Piece.Kind.GARAGE_EXIT:
			if active_garage != null:
				var landing := entered_garage.arrival(current_street)
				var exit_marker := piece.get_node_or_null(piece.exit_landing) as Marker2D
				if exit_marker != null and current_street.is_ancestor_of(exit_marker):
					landing = current_street.to_local(exit_marker.global_position)
				active_garage = null
				entered_garage = null
				state.leave_trip_shelter()
				place_player(landing.x)
	refresh_scene()
	moved.emit()

func vehicle_key(piece: Piece) -> String:
	if piece.stable_id in POSTAL_VEHICLE_IDS:
		return piece.stable_id
	var area := active_area()
	return "street/" + str(room_keys[area]) + "/" + piece_key(area, piece)

func nearby_vehicle() -> String:
	for piece: Piece in room_pieces.get(active_area(), []):
		if piece.kind == Piece.Kind.VEHICLE and in_reach(piece): return vehicle_key(piece)
	return ""

func is_bright() -> bool:
	return not is_instance_valid(current_street) or (inside.room_light if inside != null else active_area().daylight)

func update_lighting() -> void:
	if not is_instance_valid(shade): return
	shade.visible = not is_bright()
	if not shade.visible: return
	shade.size = size
	lighting.set_shader_parameter("interior_size", shade.size)
	lighting.set_shader_parameter("lamp_position", world.position + (world_hero.position + Vector2(16.0 * facing, -72.0)) * world.scale)
	lighting.set_shader_parameter("facing", facing)
	lighting.set_shader_parameter("lamp_on", state.flashlight_on)
	lighting.set_shader_parameter("ambient_light", 0.42)

func update_interaction_visuals() -> void:
	refresh_scene()
	moved.emit()

func minimap_window() -> Dictionary:
	if not is_instance_valid(current_street): return {"cells": {}, "links": []}
	var center := current_street.minimap_cell
	var cells := {}
	for point in map_positions:
		var local: Vector2i = point - center
		if absi(local.x) <= 1 and absi(local.y) <= 1:
			cells[local] = {"name": map_positions[point].display_name, "visited": visited.has(point), "current": local == Vector2i.ZERO}
	var links := []
	for pair in passages.values():
		if pair.size() != 2 or destination(pair[0][1]).is_empty() or destination(pair[1][1]).is_empty(): continue
		var from: Vector2i = pair[0][0].minimap_cell - center
		var to: Vector2i = pair[1][0].minimap_cell - center
		if cells.has(from) and cells.has(to): links.append([from, to])
	return {"cells": cells, "links": links}

func apply_enemy_hit(hit: Dictionary) -> void:
	var penalty := int(hit.time_penalty * 1000)
	if state.sheltered_ms >= 0:
		state.sheltered_ms = maxi(0, state.sheltered_ms - penalty)
	else:
		state.trip_deadline_ms -= penalty
	motion.apply_slow(float(hit.slow_seconds), float(hit.slow_multiplier))
	player_attacked.emit(float(hit.time_penalty))

func auto_manage_flashlight() -> bool:
	if state != null and state.flashlight_on and is_bright():
		state.flashlight_on = false
		lighting_changed.emit()
		return true
	return false

func setup_footsteps() -> void:
	footstep_audio = AudioStreamPlayer.new()
	add_child(footstep_audio)
	for mode in ["walk", "run"]:
		var stream := load("res://assets/audio/footsteps/" + mode + "_loop.wav").duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		footstep_streams[mode] = stream

func update_footsteps() -> void:
	if not is_instance_valid(footstep_audio): return
	var mode := ("run" if motion.running else "walk") if motion.moving else ""
	if mode == footstep_mode: return
	footstep_mode = mode
	footstep_audio.stop()
	if not mode.is_empty():
		footstep_audio.stream = footstep_streams[mode]
		footstep_audio.volume_db = (-12.0 if mode=="run" else -9.0)+linear_to_db(1.25 if mode=="run" else .75)
		footstep_audio.play()
