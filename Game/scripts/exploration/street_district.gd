@tool
extends Resource
## Add street scenes here. Only registered rooms take part in navigation.

@export var streets: Array[PackedScene] = []
@export_tool_button("检查出口配对", "NodeWarning") var check_connections := validate_connections

const Street = preload("res://scripts/exploration/street_map.gd")
const Piece = preload("res://scripts/exploration/street_piece.gd")

func has_station(station: String) -> bool:
	for scene in streets:
		if scene == null: continue
		var room := scene.instantiate()
		if room == null: continue
		var matches := false
		if room is Street:
			for node in room.find_children("*", "Node2D", true, false):
				if node is Piece and node.kind == Piece.Kind.STATION and node.station_name == station:
					matches = true
					break
		room.free()
		if matches: return true
	return false

func collect_links(node: Node, id: String, found: Dictionary, issues: PackedStringArray) -> void:
	for child in node.get_children():
		if child is Piece and child.kind == Piece.Kind.LINK:
			if child.pair_id.is_empty():
				issues.append("%s / %s 缺少连接编号。" % [id, child.name])
			else:
				if not found.has(child.pair_id): found[child.pair_id] = []
				found[child.pair_id].append([id, child.other_street_id])
		collect_links(child, id, found, issues)

func validate_connections() -> void:
	var issues := PackedStringArray()
	var pairs := {}
	var room_ids := {}
	var cells := {}
	for scene in streets:
		if scene == null: continue
		var node := scene.instantiate()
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
	if issues.is_empty():
		print("街道检查通过：%d 张街道，%d 对切换点。" % [room_ids.size(), pairs.size()])
	else:
		for issue in issues: push_warning(issue)
