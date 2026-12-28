extends "res://scripts/exploration/street_editor_bridge.gd"

const Rail = preload("res://scripts/cabin_map.gd")
const StationScene = preload("res://scenes/exploration/authored/pieces/station.tscn")
const OrdinaryBlock = preload("res://scenes/exploration/authored/ordinary_block.tscn")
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
var dirty_rooms := {}
var created := {}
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
	if error.is_empty(): error = stage_changes()
	var connections: Array = []
	var blocks: Array = []
	if error.is_empty():
		for key in rooms:
			var room: Street = rooms[key]
			var entrances := []
			for node in room.find_children("*", "Node2D", true, false):
				if node is Piece and node.kind == Piece.Kind.STATION: entrances.append(node.station_name)
			blocks.append({"key": created.get(key, key), "name": room.display_name,
				"stations": entrances, "cell": [room.minimap_cell.x, room.minimap_cell.y]})
		for id in pairs:
			var endpoints: Array = []
			for endpoint in pairs[id]:
				var node: Piece = endpoint.node
				endpoints.append({"station": created.get(endpoint.station, endpoint.station), "x": node.position.x,
					"prompt": node.link_prompt, "path": str(rooms[endpoint.station].get_path_to(node))})
			connections.append({"id": id, "ends": endpoints})
	for room in rooms.values(): room.free()
	result({"connections": connections, "blocks": blocks, "created": created, "files": staged,
		"closed_stations": Rail.LINE_AVAILABILITY.closed_stations} if error.is_empty() else {"error": error}, 0 if error.is_empty() else 1)

func edit_graph(request: Dictionary) -> String:
	match request.get("action"):
		"list": return ""
		"create": return create_room(request)
		"connect": return connect_stations(request)
		"edit", "remove": return change_pair(request)
		"layout": return edit_layout(request)
	return "未知操作。"

# A layout is a single revision. Validate all positions together so two blocks can swap cells.
func edit_layout(request: Dictionary) -> String:
	var cells: Variant = request.get("cells")
	var additions: Variant = request.get("additions", [])
	var operations: Variant = request.get("changes", [])
	var bindings: Variant = request.get("bindings", {})
	var names: Variant = request.get("names", {})
	if not cells is Dictionary or not additions is Array or not operations is Array or not bindings is Dictionary or not names is Dictionary:
		return "街区总图数据不完整。"
	for entry in additions:
		if not entry is Dictionary or not entry.get("key") is String or not cells.has(entry.key): return "新街区缺少格子。"
		var error := create_room(entry)
		if not error.is_empty(): return error
	for key in bindings:
		if not rooms.has(key) or not bindings[key] is String: return "找不到要放置站口的街区。"
		var error := attach_station(key, bindings[key])
		if not error.is_empty(): return error
	for key in names:
		if not rooms.has(key) or not names[key] is String or names[key].strip_edges().is_empty() or names[key].length() > 60:
			return "街区名称需要 1 至 60 个字符。"
		rooms[key].display_name = names[key].strip_edges()
		dirty_rooms[rooms[key]] = true
	for key in cells:
		var point: Variant = cells[key]
		if not rooms.has(key) or not is_vector(point) or point[0] != int(point[0]) or point[1] != int(point[1]):
			return "街区坐标必须是两个整数。"
		var room: Street = rooms[key]
		var cell := Vector2i(int(point[0]), int(point[1]))
		if room.minimap_cell != cell:
			room.minimap_cell = cell
			dirty_rooms[room] = true
	var occupied := {}
	for room: Street in rooms.values():
		if occupied.has(room.minimap_cell): return "两个街区不能占用同一格。"
		occupied[room.minimap_cell] = true
	for operation in operations:
		if not operation is Dictionary: return "无效的连接操作。"
		var error := ""
		match operation.get("action"):
			"connect": error = connect_stations(operation)
			"edit", "remove": error = change_pair(operation)
			_: return "无效的连接操作。"
		if not error.is_empty(): return error
	# Persist changes in facing for the scene editor too, without moving the exit or landing.
	for pair in pairs.values():
		if pair.size() != 2: continue
		for i in 2:
			var src: Street = rooms[pair[i].station]
			var dst: Street = rooms[pair[1-i].station]
			if not dirty_rooms.has(src) and not dirty_rooms.has(dst): continue
			var node: Piece = pair[i].node
			var direction := Piece.direction_to_cell(src.minimap_cell, dst.minimap_cell)
			if node.link_art_direction == direction: continue
			node.apply_link_direction(direction)
			node.link_art_direction = direction
			src.set_editable_instance(node, true)
			dirty_rooms[src] = true
	return ""

func owned(parent: Node, node: Node, room: Street) -> void:
	parent.add_child(node, true)
	node.owner = room

func create_room(request: Dictionary) -> String:
	var station: Variant = request.get("station", "")
	if not station is String or (station.is_empty() and not request.has("key")):
		return "请选择站点或新建普通街区。"
	if not station.is_empty() and (not Rail.STATIONS.has(station) or rooms.has(station) or station in created.values()):
		return "请选择线路图上尚无探索关卡的站点。"
	var key: String = request.get("key", station)
	var label: Variant = request.get("name", station)
	if rooms.has(key) or key.is_empty() or not label is String or label.strip_edges().is_empty() or label.length() > 60:
		return "请填写有效且不重复的街区信息。"
	var id: String = "street_" + Crypto.new().generate_random_bytes(8).hex_encode()
	var path := DIRECTORY + id + ".tscn"
	if FileAccess.file_exists(path): return "关卡文件已存在。"
	# Pack an independent copy so edits to the new street never change the template.
	var room := OrdinaryBlock.instantiate() as Street
	room.display_name = label.strip_edges()
	room.street_id = id
	room.scene_file_path = path
	var occupied := {}
	for existing: Street in rooms.values(): occupied[existing.minimap_cell] = true
	var neighbor: Street = rooms.get(request.get("near"))
	room.minimap_cell = free_cell(neighbor.minimap_cell if neighbor != null else Vector2i.ZERO, occupied)
	rooms[key] = room
	created[key] = path
	dirty_rooms[room] = true
	return "" if station.is_empty() else attach_station(key, station)

func attach_station(key: String, station: String) -> String:
	if station in Rail.LINE_AVAILABILITY.closed_stations:
		return station + "站已封闭，无法放置站口。"
	if not Rail.STATIONS.has(station) or (station != key and rooms.has(station)) or station in created.values():
		return "请选择尚未绑定地表入口的地铁站。"
	var room: Street = rooms[key]
	var middle := room.get_node_or_null("Middle") as Node2D
	if middle == null: return "街区缺少 Middle 节点。"
	for node in room.find_children("*", "Node2D", true, false):
		if node is Piece and node.kind == Piece.Kind.STATION: return "这个街区已有站口。"
	var span := reachable_span(room)
	var x := maxf(650, span.x + 510)
	var used := middle.get_children().filter(func(child): return child is Piece and child.kind != Piece.Kind.DECORATION)
	while x < span.y - 50 and used.any(func(child): return child.position.x >= x - 550 and child.position.x <= x + 140):
		x += 160
	if x >= span.y - 50: return "这条街没有足够的站口空位，请先在街景中挪开其他物件。"
	var portal := StationScene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Piece
	portal.name = "地铁站"
	portal.position = Vector2(x, room.floor_y)
	portal.station_name = station
	owned(middle, portal, room)
	room.set_editable_instance(portal, true)
	created[key] = station
	dirty_rooms[room] = true
	return ""

func free_cell(origin: Vector2i, occupied: Dictionary) -> Vector2i:
	for radius in range(1, occupied.size() + 2):
		for step in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var cell: Vector2i = origin + step * radius
			if not occupied.has(cell): return cell
	return origin

func connect_stations(request: Dictionary) -> String:
	if not request.get("from") is String or not request.get("to") is String: return "请选择两个街区。"
	var a: String = request.from
	var b: String = request.to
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
	var left := add_endpoint(first, second, room_label(b), pair_id, direction)
	var right := add_endpoint(second, first, room_label(a), pair_id, -direction)
	if left == null or right == null: return "街面没有空余出口位置，请先挪开其他物件。"
	pairs[pair_id] = [{"station": a, "node": left}, {"station": b, "node": right}]
	dirty_rooms[first] = true
	dirty_rooms[second] = true
	if request.has("ends"):
		return change_pair({"id": pair_id, "ends": request.ends, "action": "edit"})
	return ""

func room_label(key: String) -> String:
	var name: String = created.get(key, key)
	return name if Rail.STATIONS.has(name) else rooms[key].display_name

# Do not put automatic exits behind the barricade at the end of a street.
func reachable_span(room: Street) -> Vector2:
	var span := room.walk_range
	var start := room.spawn().x
	for node in room.get_node("Middle").get_children():
		if not node is Piece: continue
		var bound: Rect2 = node.area_bounds(room, "Body/Shape")
		if not bound.has_area() or bound.position.y >= room.floor_y or bound.end.y <= room.floor_y - 85: continue
		if bound.end.x < start: span.x = maxf(span.x, bound.end.x + 8)
		elif bound.position.x > start: span.y = minf(span.y, bound.position.x - 8)
	return span

func add_endpoint(room: Street, target: Street, destination_name: String, id: String, direction: Vector2i) -> Piece:
	var right := direction in [Vector2i.RIGHT, Vector2i.UP]
	var middle := room.get_node("Middle") as Node2D
	var span := reachable_span(room)
	var at := (span.y - 140.0) if right else (span.x + 140.0)
	var step := -165.0 if right else 165.0
	var used := middle.get_children().filter(func(child): return child is Piece and child.kind != Piece.Kind.DECORATION)
	while at >= span.x and at <= span.y and used.any(func(child): return absf(child.position.x - at) < 145):
		at += step
	if at < span.x or at > span.y: return null
	var scene: PackedScene = LINK_SCENES[direction]
	var node := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Piece
	node.title = Piece.destination_label(destination_name)
	node.name = node.title.validate_node_name()
	node.pair_id = id
	node.other_street_id = target.identity()
	node.position = Vector2(at, room.floor_y)
	owned(middle, node, room)
	room.set_editable_instance(node, true)
	node.get_node("Arrival").position.x = -36.0 if right else 36.0
	return node

func change_pair(request: Dictionary) -> String:
	if not request.get("id") is String: return "请指定连接。"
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
			if not update is Dictionary or not update.get("prompt") is String or update.prompt.length() > 200:
				return "请为两端提供有效的横坐标与交互提示。"
			if update.get("x") != null:
				if not numeric(update.x): return "请填写有效的出口横坐标。"
				var span := reachable_span(room)
				if not is_equal_approx(node.position.x, float(update.x)) and (update.x < span.x or update.x > span.y):
					return room.display_name + "的出口在路障外或超出步行范围。"
				node.position.x = update.x
			node.link_prompt = update.prompt.strip_edges()
		dirty_rooms[room] = true
	if remove: pairs.erase(id)
	return ""

func stage_changes() -> String:
	# Multiple edits can touch the same scene. Pack its final state only once.
	var new_streets := false
	for room: Street in dirty_rooms:
		var packed := PackedScene.new()
		var path := room.scene_file_path
		if packed.pack(room) != OK or not save_file(packed, path):
			return "Godot 无法保存街区：" + room.display_name
		if not District.streets.any(func(scene): return scene.resource_path == path):
			packed.take_over_path(path)
			District.streets.append(packed)
			new_streets = true
	if new_streets and not save_file(District, REGISTRY): return "Godot 无法更新街区登记。"
	return ""

func save_file(data: Resource, path: String) -> bool:
	var filename := "graph_%d.%s" % [staged.size(), path.get_extension()]
	if ResourceSaver.save(data, output.path_join(filename)) != OK: return false
	staged[path] = filename
	return true
