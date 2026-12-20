extends "res://scripts/exploration/street_editor_bridge.gd"

const Rail = preload("res://scripts/cabin_map.gd")
const StationScene = preload("res://scenes/exploration/authored/pieces/station.tscn")
const GroundScene = preload("res://scenes/exploration/authored/pieces/ground.tscn")
const LINK_SCENES := {
	Vector2i.UP: preload("res://scenes/exploration/authored/pieces/link_front.tscn"),
	Vector2i.DOWN: preload("res://scenes/exploration/authored/pieces/link_back.tscn"),
	Vector2i.LEFT: preload("res://scenes/exploration/authored/pieces/link_left.tscn"),
	Vector2i.RIGHT: preload("res://scenes/exploration/authored/pieces/link_right.tscn"),
}
const DIRECTORY := "res://scenes/exploration/authored/"
const REGISTRY := DIRECTORY + "street_district.tres"

var rooms := {}
var pairs := {}
var staged := {}
var output := ""

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		result({"error": "缺少关卡编辑参数。"}, 1)
		return
	output = args[1]
	var request: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var scenes := District.editor_scenes()
	for station in scenes:
		var room: Street = scenes[station].instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		rooms[station] = room
		for node in room.find_children("*", "Node2D", true, false):
			if node is Piece and node.kind == Piece.Kind.LINK and not node.pair_id.is_empty():
				if not pairs.has(node.pair_id): pairs[node.pair_id] = []
				pairs[node.pair_id].append({"station": station, "node": node})
	var error := edit_graph(request) if request is Dictionary else "无效请求。"
	var connections: Array = []
	if error.is_empty():
		for id in pairs:
			var endpoints: Array = []
			for endpoint in pairs[id]:
				var node: Piece = endpoint.node
				endpoints.append({"station": endpoint.station, "x": node.position.x,
					"prompt": node.link_prompt, "path": str(rooms[endpoint.station].get_path_to(node))})
			connections.append({"id": id, "ends": endpoints})
	for room in rooms.values(): room.free()
	result({"connections": connections, "files": staged} if error.is_empty() else {"error": error}, 0 if error.is_empty() else 1)

func edit_graph(request: Dictionary) -> String:
	match request.get("action"):
		"list": return ""
		"create": return create_station(request)
		"connect": return connect_stations(request)
		"edit", "remove": return change_pair(request)
	return "未知操作。"

func owned(parent: Node, node: Node, room: Street) -> void:
	parent.add_child(node, true)
	node.owner = room

func create_station(request: Dictionary) -> String:
	var station: Variant = request.get("station")
	if not station is String or not Rail.STATIONS.has(station) or rooms.has(station):
		return "请选择线路图上尚无探索关卡的站点。"
	var id: String = "street_" + station.sha256_text().left(16)
	var path := DIRECTORY + id + ".tscn"
	if FileAccess.file_exists(path): return "关卡文件已存在。"
	var room := Street.new()
	room.name = "Street"
	room.display_name = station
	room.street_id = id
	room.walk_range = Vector2(24, 4223)
	room.camera_limits = Vector2(0, 4247)
	var occupied := {}
	for existing: Street in rooms.values(): occupied[existing.minimap_cell] = true
	var origin := Vector2i.ZERO
	var neighbor: Street = rooms.get(request.get("near"))
	if neighbor != null: origin = neighbor.minimap_cell
	room.minimap_cell = free_cell(origin, occupied)
	for layer_name in ["Rear", "Middle", "Front"]:
		var layer := Node2D.new()
		layer.name = layer_name
		layer.z_index = {"Rear": 0, "Middle": 1, "Front": 4}[layer_name]
		owned(room, layer, room)
	var middle := room.get_node("Middle")
	var ground := GroundScene.instantiate() as Node2D
	ground.position.y = room.floor_y
	owned(middle, ground, room)
	var portal := StationScene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Piece
	portal.name = "地铁站"
	portal.position = Vector2(650, room.floor_y)
	portal.station_name = station
	owned(middle, portal, room)
	room.set_editable_instance(portal, true)
	var spawn := Marker2D.new()
	spawn.name = "Spawn"
	spawn.position = portal.position + portal.get_node("Arrival").position
	owned(room, spawn, room)
	var packed := PackedScene.new()
	if packed.pack(room) != OK or not save_file(packed, path):
		room.free()
		return "Godot 无法保存新关卡。"
	room.free()
	packed.take_over_path(path)
	District.streets.append(packed)
	return "" if save_file(District, REGISTRY) else "Godot 无法更新街区登记。"

func free_cell(origin: Vector2i, occupied: Dictionary) -> Vector2i:
	for radius in range(1, occupied.size() + 2):
		for step in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var cell: Vector2i = origin + step * radius
			if not occupied.has(cell): return cell
	return origin

func connect_stations(request: Dictionary) -> String:
	var a: String = request.get("from", "")
	var b: String = request.get("to", "")
	if a == b or not rooms.has(a) or not rooms.has(b): return "请选择两个不同的已登记关卡。"
	if not rooms[a].has_node("Middle") or not rooms[b].has_node("Middle"): return "两端场景都需要 Middle 节点。"
	for pair in pairs.values():
		if pair.size() == 2 and pair.any(func(end): return end.station == a) and pair.any(func(end): return end.station == b):
			return "这两个站点已经有连接。"
	var pair_id := "link_" + Crypto.new().generate_random_bytes(8).hex_encode()
	var first: Street = rooms[a]
	var second: Street = rooms[b]
	var direction := Piece.direction_to_cell(first.minimap_cell, second.minimap_cell)
	if direction == Vector2i.ZERO: return "两端的小地图坐标不能重叠。"
	var first_name := a if Rail.STATIONS.has(a) else first.display_name
	var second_name := b if Rail.STATIONS.has(b) else second.display_name
	pairs[pair_id] = [{"station": a, "node": add_endpoint(first, second, second_name, pair_id, direction)},
		{"station": b, "node": add_endpoint(second, first, first_name, pair_id, -direction)}]
	return "" if save_room(first) and save_room(second) else "Godot 无法保存连接。"

func add_endpoint(room: Street, target: Street, destination_name: String, id: String, direction: Vector2i) -> Piece:
	var scene: PackedScene = LINK_SCENES[direction]
	var right := direction in [Vector2i.RIGHT, Vector2i.UP]
	var node := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Piece
	node.title = Piece.destination_label(destination_name)
	node.name = node.title.validate_node_name()
	node.pair_id = id
	node.other_street_id = target.identity()
	var middle := room.get_node("Middle") as Node2D
	var at := (room.walk_range.y - 140.0) if right else (room.walk_range.x + 140.0)
	var step := -165.0 if right else 165.0
	var used := middle.get_children().filter(func(child): return child is Piece and child.kind in [Piece.Kind.LINK, Piece.Kind.STATION, Piece.Kind.OBSTACLE])
	while at >= room.walk_range.x and at <= room.walk_range.y and used.any(func(child): return absf(child.position.x - at) < 140):
		at += step
	node.position = Vector2(clampf(at, room.walk_range.x, room.walk_range.y), room.floor_y)
	owned(middle, node, room)
	room.set_editable_instance(node, true)
	node.get_node("Arrival").position.x = -36.0 if right else 36.0
	return node

func change_pair(request: Dictionary) -> String:
	var id: Variant = request.get("id")
	var pair: Array = pairs.get(id, [])
	if pair.size() != 2: return "找不到完整的双向连接，请重新读取或在 Godot 检查端点。"
	if pair[0].station == pair[1].station: return "连接的两端须属于不同站点。"
	var remove: bool = request.action == "remove"
	var values: Variant = request.get("ends")
	if not remove and not values is Dictionary: return "缺少连接端点设置。"
	for endpoint in pair:
		var room: Street = rooms[endpoint.station]
		var node: Piece = endpoint.node
		if node.owner != room: return "此连接由共享部件管理，请在 Godot 编辑。"
		if remove:
			node.free()
		else:
			var update: Variant = values.get(endpoint.station)
			if not update is Dictionary or not numeric(update.get("x")) or not update.get("prompt") is String or update.prompt.length() > 200:
				return "请为两端提供有效的横坐标与交互提示。"
			if not is_equal_approx(node.position.x, float(update.x)) and (update.x < room.walk_range.x or update.x > room.walk_range.y):
				return "端点横坐标超出街道的步行范围。"
			node.position.x = update.x
			node.link_prompt = update.prompt.strip_edges()
		if not save_room(room): return "Godot 无法保存连接端点。"
	if remove: pairs.erase(id)
	return ""

func save_room(room: Street) -> bool:
	var packed := PackedScene.new()
	return packed.pack(room) == OK and save_file(packed, room.scene_file_path)

func save_file(data: Resource, path: String) -> bool:
	var filename := "graph_%d.%s" % [staged.size(), path.get_extension()]
	if ResourceSaver.save(data, output.path_join(filename)) != OK: return false
	staged[path] = filename
	return true
