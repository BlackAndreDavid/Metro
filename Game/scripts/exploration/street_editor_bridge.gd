extends SceneTree
## Reads and packs the same PackedScene that the game loads.

const District = preload("res://scenes/exploration/authored/street_district.tres")
const Piece = preload("res://scripts/exploration/street_piece.gd")
const Street = preload("res://scripts/exploration/street_map.gd")
const StreetLighting = preload("res://scripts/exploration/street_lighting.gd")
const StoryZone = preload("res://scripts/exploration/story_zone.gd")
const AutoRepair = preload("res://scripts/auto_repair.gd")
const Pickup = preload("res://scenes/exploration/authored/pieces/pickup.tscn")
const Vehicle = preload("res://scenes/exploration/authored/pieces/car.tscn")
const PIECES := {
	"building": "building_1", "cabinet": "cabinet", "enemy": "enemy", "pickup": "pickup",
	"npc": "npc", "vehicle": "car", "story_zone": "story_zone", "special_pickup": "special_pickup", "obstacle": "obstacle", "lamp": "lamp",
}
const TRANSFORMS := ["position", "scale", "rotation_degrees", "visible", "z_index"]
const ROOM_FIELDS := ["display_name", "walk_range", "floor_y", "daylight", "view_width",
	"camera_limits", "camera_center_y", "camera_dead_zone", "camera_response",
	"rear_scroll", "middle_scroll", "front_scroll", "rear_offset", "middle_offset", "front_offset"]
const LOOT_FIELDS := ["stable_id", "refresh_policy", "required_flag", "once_condition", "completion_flag"]
const FIELD_NAMES := {
	Piece.Kind.BUILDING: ["title", "interior_walk", "room_light"],
	Piece.Kind.STATION: ["station_message", "station_picture"],
	Piece.Kind.LINK: ["title", "link_prompt"],
	Piece.Kind.VEHICLE: ["title", "vehicle_parts"],
	Piece.Kind.CABINET: ["title", "loot_rolls", "spawn_chance", "loot_weights"],
	Piece.Kind.PICKUP: ["title", "item_kind", "spawn_chance", "special_loot", "loot_weights",
		"red_low", "red_medium", "red_high", "red_weights"],
	Piece.Kind.ENEMY: ["title", "enemy_id", "initial_facing"],
	Piece.Kind.NPC: ["title", "character_id"],
}
const SHAPE_FIELDS := ["shape_size", "disabled"]
const SPRITE_FIELDS := ["texture", "centered", "offset", "flip_h", "flip_v"]

func _initialize() -> void:
	call_deferred("run")

func result(value: Dictionary, code: int = 0) -> void:
	print("METRO_STREET_JSON " + JSON.stringify(value))
	quit(code)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 1:
		result({"error": "缺少场景站点。"}, 1)
		return
	var scenes := District.editor_scenes()
	if not scenes.has(args[0]):
		result({"error": "该站未登记正式街景。"}, 1)
		return
	var scene: PackedScene = scenes[args[0]]
	var room := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Street
	if room == null:
		result({"error": "无法打开正式街景。"}, 1)
		return
	var error := ""
	if args.size() == 3:
		var request: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		error = "无效的编辑请求。" if not request is Array else apply_changes(room, request)
		if error.is_empty():
			var packed := PackedScene.new()
			if packed.pack(room) != OK or ResourceSaver.save(packed, args[2]) != OK:
				error = "Godot 无法保存场景。"
	var nodes: Array = []
	if error.is_empty():
		describe(room, room, nodes)
	room.free()
	if not error.is_empty():
		result({"error": error}, 1)
	else:
		# Preview the real scene defaults before the first save.
		var pickup := Pickup.instantiate() as Piece
		var pickup_fields := field_values(pickup)
		pickup.free()
		var car := Vehicle.instantiate() as Piece
		var sprite := car.get_node("Art") as Sprite2D
		var vehicle := {
			"fields": field_values(car),
			"sprite": {"fields": field_values(sprite), "art": sprite_art(sprite)},
			"interaction": rect_values(car.area_bounds(car, "Interaction/Shape")),
			"arrival": encode(car.get_node("Arrival").position)
		}
		car.free()
		var dialogues := {}
		var book: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/dialogue.json"))
		if book is Dictionary:
			for id in book.nodes: dialogues[id] = book.nodes[id].get("title", id)
		result({"scene": scene.resource_path, "nodes": nodes, "palette": PIECES.keys(),
			"pickup_fields": pickup_fields, "vehicle": vehicle, "dialogues": dialogues})

func editable_fields(node: Node2D) -> Array:
	var fields := TRANSFORMS.duplicate()
	if node is Street:
		fields.append_array(ROOM_FIELDS)
	if node is StreetLighting:
		fields.append("street_saturation")
	if node is StoryZone:
		fields.append_array(["trigger_mode", "dialogue_id", "event_name", "interaction_caption", "radius",
			"pickup_kind", "frequency", "presentation", "resident_only", "required_flag", "required_item"])
	if node is Piece:
		fields.append_array(FIELD_NAMES.get(node.kind, []))
		if node.kind == Piece.Kind.PICKUP and node.story_pickup:
			fields = TRANSFORMS + ["title", "item_kind", "spawn_chance"]
		if node.kind in [Piece.Kind.PICKUP, Piece.Kind.CABINET]:
			fields.append_array(LOOT_FIELDS)
	if node is Sprite2D:
		fields.append_array(SPRITE_FIELDS)
	if node is CollisionShape2D:
		fields.append("disabled")
		if node.shape is RectangleShape2D:
			fields.append("shape_size")
	if node is Path2D:
		fields.append("curve_points")
	return fields

func encode(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x, value.y]
	if value is Texture2D:
		return value.resource_path
	return value

func field_values(node: Node2D) -> Dictionary:
	var fields := {}
	for field: String in editable_fields(node):
		match field:
			"shape_size": fields[field] = encode(node.shape.size)
			"curve_points":
				var points := []
				if node.curve != null:
					for index in range(node.curve.point_count):
						points.append([encode(node.curve.get_point_position(index)), encode(node.curve.get_point_in(index)), encode(node.curve.get_point_out(index))])
				fields[field] = points
			_: fields[field] = encode(node.get(field))
	return fields

func sprite_art(sprite: Sprite2D) -> Dictionary:
	if sprite.texture == null: return {}
	return {"rect": rect_values(sprite.get_rect()), "texture_size": encode(sprite.texture.get_size()),
		"frames": [sprite.hframes, sprite.vframes], "frame": sprite.frame, "opacity": sprite.self_modulate.a}

func describe(room: Street, node: Node2D, nodes: Array) -> void:
	var path := str(room.get_path_to(node))
	var fields := field_values(node)
	var info := {"path": path, "parent": str(room.get_path_to(node.get_parent())) if node != room else "",
		"name": str(node.name), "type": node.get_class(), "fields": fields,
		"can_add": can_add(room, node), "can_delete": can_delete(room, node)}
	if node is StreetLighting:
		info.street_tones = StreetLighting.STREET_TONES.map(func(c: Color): return [c.r, c.g, c.b])
	if node is StoryZone:
		info.kind = "STORY_ZONE"
		info.title = node.dialogue_id if not node.dialogue_id.is_empty() else node.event_name
	if node is Piece:
		info.kind = Piece.Kind.keys()[node.kind]
		info.stable_id = node.stable_id
		if node.story_pickup: info.story_pickup = true
		info.title = node.label_text()
		if node.kind == Piece.Kind.STATION: info.title = node.station_name
	if node is Sprite2D and node.texture != null:
		info.art = sprite_art(node)
	if node is Polygon2D:
		info.polygon = Array(node.polygon).map(func(point): return encode(point + node.offset))
		info.color = "#" + node.color.to_html()
	if node is CollisionShape2D and node.shape != null:
		info.bounds = rect_values(node.shape.get_rect())
	if node is Path2D and node.curve != null:
		info.curve = Array(node.curve.get_baked_points()).map(func(point): return encode(point))
	nodes.append(info)
	for child in node.get_children():
		if child is Node2D: describe(room, child, nodes)
		# Signs belong to the parent's artwork. Keep Controls out of the editable Node2D tree.
		elif child is Label and child.visible and not child.text.is_empty():
			if not info.has("labels"): info.labels = []
			info.labels.append({
				"text": child.text, "rect": rect_values(child.get_rect()),
				"size": child.get_theme_font_size("font_size"),
				"color": "#" + child.get_theme_color("font_color").to_html(),
				"align": child.horizontal_alignment, "valign": child.vertical_alignment,
				"z": child.z_index, "after_node": nodes.size() - 1,
			})

func rect_values(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

func can_add(room: Street, node: Node2D) -> bool:
	return node != room and ((node.name == &"Middle" and node.get_parent() is Street)
		or (node.name == &"Interior" and node.get_parent() is Piece and node.get_parent().kind == Piece.Kind.BUILDING))

func can_delete(room: Street, node: Node2D) -> bool:
	if node is StoryZone: return node.owner == room
	return node is Piece and node.owner == room and node.kind in [
		Piece.Kind.BUILDING, Piece.Kind.CABINET, Piece.Kind.ENEMY, Piece.Kind.PICKUP,
		Piece.Kind.NPC, Piece.Kind.VEHICLE, Piece.Kind.OBSTACLE, Piece.Kind.DECORATION]

func apply_changes(room: Street, changes: Array) -> String:
	var pickup_ids := {}
	for change in changes:
		if not change is Dictionary or not change.get("path") is String:
			return "编辑请求缺少节点路径。"
		var node := room.get_node_or_null(NodePath(change.path)) as Node2D
		if node == null or (node != room and not room.is_ancestor_of(node)):
			return "节点已移动或删除，请重新读取场景：" + change.path
		match change.get("op"):
			"set":
				if not change.get("field") in editable_fields(node) or not change.has("value"):
					return "此节点不支持该属性。"
				var error := set_field(node, change.field, change.value)
				if not error.is_empty(): return change.path + " / " + change.field + " " + error
				make_editable(room, node.owner)
			"add":
				if not PIECES.has(change.get("piece")) or not can_add(room, node):
					return "请选择街道、建筑内侧或地库的物件组。"
				var fields: Variant = change.get("fields", {"position": change.get("position")})
				if not fields is Dictionary or not is_vector(fields.get("position")):
					return "放置坐标无效。"
				if change.has("fields"):
					var label: Variant = change.get("name")
					if change.piece not in ["pickup", "cabinet", "vehicle"] or not label is String or label.is_empty() or label.length() > 100 or label.validate_node_name() != label:
						return "放置的物件名称无效。"
				if change.has("fields") and change.piece == "pickup":
					if pickup_ids.is_empty():
						var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/items.json"))
						if not catalog is Dictionary: return "无法读取物品目录。"
						for item in catalog.get("items", []):
							if not item.get("deleted", false):
								pickup_ids[item.get("runtime_id", item.id)] = true
					if not pickup_ids.has(fields.get("item_kind")):
						return "物品已删除或不存在，请重新读取物品目录。"
				var path := "res://scenes/exploration/authored/pieces/%s.tscn" % PIECES[change.piece]
				var added := load(path).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node2D
				if added is StoryZone: added.event_name = ""
				if change.has("fields"): added.name = change.name
				for field in fields:
					if field not in editable_fields(added):
						added.free()
						return "此物件不支持该属性。"
					var error := set_field(added, field, fields[field])
					if not error.is_empty():
						added.free()
						return str(change.get("name", change.path)) + " / " + field + " " + error
				if added.stable_id.is_empty():
					added.stable_id = new_id()
				make_editable(room, node.owner)
				node.add_child(added, true)
				added.owner = room
				room.set_editable_instance(added, true)
			"delete":
				if not can_delete(room, node):
					return "此节点由部件或连接管理，请在 Godot 编辑。"
				node.free()
			_: return "未知的场景编辑操作。"
	return validate_loot(room)

func new_id() -> String:
	return "object_" + Crypto.new().generate_random_bytes(6).hex_encode()

func validate_loot(room: Street) -> String:
	Piece.Items.reload()
	if not Piece.Items.permit_errors.is_empty(): return "content/items.json " + Piece.Items.permit_errors[0]
	var ids := {}
	var controlled := {}
	for node in room.find_children("*", "Node2D", true, false):
		if not node is Piece or node.kind not in [Piece.Kind.PICKUP, Piece.Kind.CABINET]: continue
		var path := str(room.get_path_to(node))
		if node.refresh_policy != 0 and node.stable_id.is_empty():
			node.stable_id = new_id()
			make_editable(room, node.owner)
		var error: String = node.loot_error()
		if not error.is_empty(): return path + " " + error
		if node.kind == Piece.Kind.PICKUP and Piece.Items.reserved(node.item_kind):
			var item := Piece.Items.runtime_id(node.item_kind)
			if controlled.has(item): return path + " 与 " + controlled[item] + " 重复放置了管制物品。"
			controlled[item] = path
		if node.stable_id.is_empty(): continue
		var area: Node = node.loot_room()
		if area != room and (area == null or area.street_id.is_empty()):
			if node.refresh_policy != 0: return path + " 所属地库缺少稳定编号。"
			continue
		var key: String = ("" if area == room else area.street_id + "/") + node.stable_id
		if ids.has(key) and (node.refresh_policy != 0 or ids[key].refresh_policy != 0):
			return "%s 与 %s 的稳定编号重复：%s" % [path, room.get_path_to(ids[key]), key]
		ids[key] = node
	if not controlled.is_empty():
		for scene in District.streets:
			if scene == null or scene.resource_path == room.scene_file_path: continue
			var other: Node = scene.instantiate()
			var conflict := ""
			for node in other.find_children("*", "Node2D", true, false):
				if not node is Piece or node.kind != Piece.Kind.PICKUP: continue
				var item := Piece.Items.runtime_id(node.item_kind)
				if controlled.has(item):
					conflict = "%s 与 %s / %s 重复放置了管制物品。" % [controlled[item], scene.resource_path, other.get_path_to(node)]
					break
			other.free()
			if not conflict.is_empty(): return conflict
	return ""

func make_editable(room: Street, owner: Node) -> void:
	while owner != null and owner != room:
		room.set_editable_instance(owner, true)
		owner = owner.owner

func numeric(value: Variant, maximum: float = 100000.0) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and absf(float(value)) <= maximum

func is_vector(value: Variant) -> bool:
	return value is Array and value.size() == 2 and numeric(value[0]) and numeric(value[1])

func vector(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))

func set_field(node: Node2D, field: String, value: Variant) -> String:
	var current: Variant = node.get(field) if field not in ["shape_size", "curve_points"] else null
	if field in ["texture", "station_picture"]:
		var texture: Texture2D
		if value != null and value != "":
			if not value is String or not value.begins_with("res://assets/") or ".." in value or value.get_extension().to_lower() not in ["png", "svg"]:
				return "贴图路径须为项目 assets 目录内的 PNG 或 SVG。"
			texture = ResourceLoader.load(value, "Texture2D") as Texture2D
			if texture == null: return "未找到贴图，请先在 Godot 导入：" + value
		node.set(field, texture)
	elif field == "shape_size":
		if not is_vector(value) or minf(value[0], value[1]) <= 0: return "碰撞尺寸须大于零。"
		node.shape = node.shape.duplicate()
		node.shape.size = vector(value)
	elif field == "curve_points":
		if not value is Array or value.size() > 128: return "路径最多可编辑 128 个顶点。"
		var curve := Curve2D.new()
		curve.resource_local_to_scene = true
		for point in value:
			if not point is Array or point.size() != 3 or not point.all(is_vector): return "每个顶点需要位置、入切线和出切线。"
			curve.add_point(vector(point[0]), vector(point[1]), vector(point[2]))
		node.curve = curve
	elif current is Vector2:
		if not is_vector(value): return "坐标须为两个有效数字。"
		if field == "scale" and (is_zero_approx(value[0]) or is_zero_approx(value[1])): return "缩放不可为零。"
		if field in ["walk_range", "camera_limits", "interior_walk"] and value[0] >= value[1]: return "区间右值须大于左值。"
		node.set(field, vector(value))
	elif current is bool and value is bool:
		node.set(field, value)
	elif (current is float or current is int) and numeric(value):
		if field in ["refresh_policy", "once_condition"] and (value != floor(value) or value < 0 or value > (3 if field == "refresh_policy" else 2)): return "刷新选项无效。"
		if field == "street_saturation" and (value < 0 or value > 1): return "街景饱和度须在 0 到 1 之间。"
		if field in ["red_low", "red_medium", "red_high"] and (value < 0 or value > 100): return "红色物资概率须在 0 到 100 之间。"
		if field in ["trigger_mode", "frequency", "presentation"] and (value != floor(value) or value < 0 or value > (3 if field == "frequency" else 2)): return "对话触发选项无效。"
		if field == "radius" and value < 1: return "触发半径至少为 1。"
		if field == "spawn_chance" and (value < 0 or value > 1): return "概率须在 0 到 1 之间。"
		if field == "loot_rolls" and (value != floor(value) or value < 1 or value > 16): return "掉落次数须在 1 到 16 之间。"
		if field == "z_index" and absf(value) > 4096: return "超出 Godot 绘制层级范围。"
		if field == "initial_facing" and value not in [-1, 1]: return "朝向为 -1 或 1。"
		if field in ["view_width", "camera_response"] and value <= 0: return "此参数须大于零。"
		node.set(field, int(value) if current is int else float(value))
	elif current is String and value is String and value.length() <= 1024:
		if field == "dialogue_id" and value != "":
			var book: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/dialogue.json"))
			if not book is Dictionary or not book.nodes.has(value): return "未找到对白节点，请先在剧情页保存。"
		node.set(field, value)
	elif field == "vehicle_parts" and value is Dictionary:
		var parts := {}
		for id in value:
			if not AutoRepair.DEFAULT_PARTS.has(id) or not numeric(value[id]) or value[id] < 0 or value[id] != floor(value[id]):
				return "汽车零件数量须为非负整数。"
			parts[id] = int(value[id])
		node.vehicle_parts = parts
	elif field in ["loot_weights", "red_weights"] and value is Dictionary and value.size() <= 128:
		var weights: Dictionary[String, float] = {}
		for id in value:
			if not id is String or id.is_empty() or not numeric(value[id]) or value[id] <= 0:
				return "物资权重须为正数。"
			weights[id] = value[id]
		node.set(field, weights)
	else:
		return "属性类型不匹配：" + field
	return ""
