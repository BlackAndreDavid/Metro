@tool
extends Resource
## Add street scenes here. Only registered rooms take part in navigation.

@export var streets: Array[PackedScene] = []
@export_tool_button("检查出口配对", "NodeWarning") var check_connections := validate_connections

const Rail = preload("res://scripts/cabin_map.gd")
const Street = preload("res://scripts/exploration/street_map.gd")
const Piece = preload("res://scripts/exploration/street_piece.gd")

func station_scenes() -> Dictionary:
	var scenes := {}
	for scene in streets:
		if scene == null: continue
		var room := scene.instantiate()
		if room == null: continue
		if room is Street:
			for node in room.find_children("*", "Node2D", true, false):
				if node is Piece and node.kind == Piece.Kind.STATION and Rail.station_open(node.station_name):
					# Match AuthoredSurface.setup: the last registered entrance wins (四平路).
					scenes[node.station_name] = scene
		room.free()
	return scenes

func has_station(station: String) -> bool:
	return station_scenes().has(station)

func editor_scenes() -> Dictionary:
	# Also expose registered side streets to both editors without creating departure stations.
	var scenes := station_scenes()
	for scene in streets:
		if scene != null and scenes.find_key(scene) == null:
			scenes[scene.resource_path] = scene
	return scenes

func collect_links(node: Node, id: String, found: Dictionary, issues: PackedStringArray) -> void:
	for child in node.get_children():
		if child is Piece and child.kind == Piece.Kind.LINK:
			if child.pair_id.is_empty():
				issues.append("%s / %s 缺少连接编号。" % [id, child.name])
			else:
				if not found.has(child.pair_id): found[child.pair_id] = []
				found[child.pair_id].append([id, child.other_street_id])
		collect_links(child, id, found, issues)

func issues() -> PackedStringArray:
	var issues := PackedStringArray()
	var pairs := {}
	var room_ids := {}
	var cells := {}
	for scene in streets:
		if scene == null:
			issues.append("街道目录中有空场景。")
			continue
		var node := scene.instantiate()
		if node == null:
			issues.append("街道无法实例化：" + scene.resource_path)
			continue
		var street := node as Street
		if street == null:
			issues.append("街道目录有一个场景未绑定街道脚本：" + scene.resource_path)
		else:
			var id := street.identity()
			if room_ids.has(id): issues.append("街道 ID 重复：" + id)
			if cells.has(street.minimap_cell): issues.append("小地图格重复：" + street.display_name)
			room_ids[id] = true
			cells[street.minimap_cell] = true
			collect_links(street, id, pairs, issues)
		node.free()
	for pair_id in pairs:
		var pair: Array = pairs[pair_id]
		if pair.size() != 2:
			issues.append("连接 %s 需要两端，实际为 %d 端。" % [pair_id, pair.size()])
		elif (not pair[0][1].is_empty() and pair[0][1] != pair[1][0]) or (not pair[1][1].is_empty() and pair[1][1] != pair[0][0]):
			issues.append("连接 %s 的指定目标不匹配。" % pair_id)
	return issues

func validate_connections() -> void:
	var problems := issues()
	if problems.is_empty():
		print("街道检查通过：%d 张街道。" % streets.size())
	else:
		for issue in problems: push_warning(issue)
