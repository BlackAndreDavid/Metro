@tool
extends RefCounted

const Street = preload("res://scripts/exploration/street_scene.gd")
const Prop = preload("res://scripts/exploration/street_prop.gd")
const PATH := "res://scenes/exploration/street_layout.tscn"

static func apply(data: Dictionary, scene: PackedScene) -> PackedStringArray:
	var errors := PackedStringArray()
	if scene == null or data.is_empty():
		return errors
	var root := scene.instantiate()
	var streets := {}
	var pairs := {}
	var rows := {}
	var grid := {}
	if not data.has("street_starts"):
		data["street_starts"] = []
	data["street_scenes"] = {}
	data["scene_exits"] = []
	data["scene_visuals"] = []
	data["scene_obstacles"] = []
	for node in root.get_children():
		if not node is Street:
			continue
		var street := node as Street
		if street.street_id.is_empty() or streets.has(street.street_id):
			errors.append("街道 ID 为空或重复：" + street.street_id)
			continue
		var row := street.legacy_row
		if row >= 0 and (row >= data.cell_names.size() or rows.has(row)):
			errors.append("街道行号重复或超界：" + street.street_id)
			continue
		if row < 0:
			row = data.cell_names.size()
			var cells := []
			for column in range(maxi(1, ceili(street.length_px / float(data.segment)))):
				cells.append(street.display_name)
			data.cell_names.append(cells)
			while data.street_starts.size() < row:
				data.street_starts.append(0)
			data.street_starts.append(street.start_x)
		streets[street.street_id] = row
		rows[row] = true
		if not street.underground and grid.has(street.minimap_position):
			errors.append("小地图格重复：" + street.street_id)
		if not street.underground:
			grid[street.minimap_position] = true
		data.street_scenes[row] = {"name": street.display_name, "grid": street.minimap_position,
			"underground": street.underground, "view": street.view_width, "limited": street.use_camera_bounds,
			"bounds": street.camera_bounds, "dead_zone": street.dead_zone, "speed": street.follow_speed,
			"end": street.start_x + street.length_px if street.legacy_row < 0 else -1}
		for prop in street.find_children("*", "Sprite2D", true, false):
			if not prop is Prop or not _visible(prop, street):
				continue
			var at: Vector2 = street.to_local(prop.global_position)
			var street_start := float(data.street_starts[row]) if row < data.street_starts.size() else 0.0
			var street_end: float = street_start + (street.length_px if street.legacy_row < 0 else float(data.segment) * data.cell_names[row].size())
			if prop.kind in [2, 4] and (at.x < street_start + 24 or at.x > street_end - 24):
				errors.append("入口在可行走范围外：" + str(prop.name))
				continue
			var props := {"row": row, "x": at.x, "reach": prop.reach, "caption": prop.display_name,
				"id": prop.element_id if not prop.element_id.is_empty() else str(street.get_path_to(prop))}
			var art := {"row": row, "at": at, "texture": prop.texture,
				"scale": prop.global_scale / street.global_scale, "rotation": prop.global_rotation - street.global_rotation,
				"color": prop.modulate * prop.self_modulate, "offset": prop.offset,
				"centered": prop.centered, "layer": prop.layer, "z": prop.z_index,
				"parallax": prop.parallax if prop.kind == 0 else 1.0}
			match prop.kind:
				0, 1, 2:
					data.scene_visuals.append(art)
			if prop.collision_width > 0 and prop.kind in [1, 4]:
				data.scene_obstacles.append({"row": row, "x": at.x + prop.collision_offset, "width": prop.collision_width})
			if prop.preserve_legacy_style and relocate_legacy(data, prop, row, at.x):
				continue
			match prop.kind:
				2:
					if prop.pair_id.is_empty():
						errors.append("切换点缺配对编号：" + str(prop.name))
						continue
					if at.x + prop.landing_offset < street_start + 24 or at.x + prop.landing_offset > street_end - 24:
						errors.append("落点在可行走范围外：" + str(prop.name))
						continue
					props.merge({"street": street.street_id, "target": prop.target_street_id, "landing": at.x + prop.landing_offset})
					if not pairs.has(prop.pair_id):
						pairs[prop.pair_id] = []
					pairs[prop.pair_id].append(props)
				3:
					var width: float = prop.building_width if prop.building_width > 0 else maxf(64, prop.get_rect().size.x * absf(prop.scale.x))
					var definition := {"id": props.id, "row": row, "x": at.x - width / 2, "width": width,
						"name": prop.display_name, "floors": prop.floors, "wall": Color("665875"),
						"scene_texture": prop.texture, "scene_art": art, "scene_interior": prop.interior_texture, "scene_door": prop.door_texture,
						"scene_reach": prop.reach, "scene_exit_x": at.x + prop.landing_offset,
						"scene_door_x": at.x + prop.door_offset}
					if prop.collision_width > 0 or not is_zero_approx(prop.collision_offset):
						var collision_width: float = prop.collision_width if prop.collision_width > 0 else width
						definition["collision"] = {"x": (width - collision_width) / 2 + prop.collision_offset, "width": collision_width}
					for child in prop.get_children():
						if child is Prop and child.kind == 6 and child.visible:
							if not definition.has("loot_points"):
								definition["loot_points"] = []
							var drop := _loot(child, row, clampf(width / 2 + child.position.x, 0, width))
							drop.floor = clampi(child.loot_floor, 0, prop.floors - 1)
							definition.loot_points.append(drop)
					_upsert(data.buildings, definition, "id")
				4:
					if prop.station_name.is_empty():
						errors.append("站口未指定站点：" + str(prop.name))
						continue
					props.merge({"name": prop.station_name, "scene_texture": prop.texture, "scene_art": art, "prompt_image": prop.prompt_image})
					_upsert(data.stations, props, "name")
				5:
					props.merge({"color": Color("677378"), "scene_texture": prop.texture, "scene_art": art})
					_upsert(data.vehicles, props, "id")
				6:
					if not prop.get_parent() is Prop or prop.get_parent().kind != 3:
						if not data.has("spawn_points"):
							data["spawn_points"] = []
						_upsert(data.spawn_points, _loot(prop, row, at.x), "id")
	for id in pairs:
		var endpoints: Array = pairs[id]
		if endpoints.size() != 2:
			errors.append("配对 %s 需要两个端点，目前 %d 个" % [id, endpoints.size()])
			continue
		var a: Dictionary = endpoints[0]
		var b: Dictionary = endpoints[1]
		if a.street == b.street or a.target != b.street or b.target != a.street:
			errors.append("配对 %s 的目标街道不互相指向" % id)
			continue
		data.scene_exits.append(a.merged({"to_row": b.row, "to_x": b.landing}))
		data.scene_exits.append(b.merged({"to_row": a.row, "to_x": a.landing}))
	root.free()
	return errors

static func _visible(node: Node2D, street: Node2D) -> bool:
	var current: Node = node
	while current != null:
		if current is CanvasItem and not current.visible:
			return false
		if current == street:
			return true
		current = current.get_parent()
	return false

static func _loot(prop: Prop, row: int, x: float) -> Dictionary:
	return {"id": prop.element_id if not prop.element_id.is_empty() else str(prop.name), "x": x,
		"row": row, "floor": 0, "container": "loose", "chance": prop.loot_chance, "rolls": 1,
		"choices": [{"kind": prop.loot_item, "weight": 1}]}

static func _upsert(entries: Array, entry: Dictionary, key: String) -> void:
	for index in entries.size():
		if entries[index].get(key) == entry[key]:
			entries[index] = entries[index].merged(entry, true)
			return
	entries.append(entry)

static func relocate_legacy(data: Dictionary, prop: Prop, row: int, position_x: float) -> bool:
	var category: String = {3:"buildings", 4:"stations", 5:"vehicles"}.get(prop.kind, "")
	if category.is_empty():
		return false
	var key := "name" if prop.kind == 4 else "id"
	var id := prop.station_name if prop.kind == 4 else prop.element_id
	for prior in data[category]:
		if prior.get(key) != id:
			continue
		var width: float = prior.get("width", 0)
		var new_x := position_x - width / 2
		if prop.kind == 3:
			for point in data.get("loot", []):
				if point.get("building") == id:
					point.x = float(point.x) + new_x - float(prior.x)
					point.row = row
			prior.name = prop.display_name
		prior.x = new_x
		prior.row = row
		return true
	return false
