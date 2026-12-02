@tool
extends Resource
## Add street scenes here. Only registered rooms take part in navigation.

@export var streets: Array[PackedScene] = []
@export_tool_button("检查出口配对", "NodeWarning") var check_connections := validate_connections

const Street = preload("res://scripts/exploration/street_map.gd")
const Piece = preload("res://scripts/exploration/street_piece.gd")
const Content = preload("res://scripts/content/content_registry.gd")
const Items = preload("res://scripts/items/item_catalog.gd")

func station_scenes() -> Dictionary:
	var result := {}
	for scene in streets:
		if scene == null: continue
		var room := scene.instantiate()
		if room == null: continue
		if room is Street:
			for node in room.find_children("*", "Node2D", true, false):
				if node is Piece and node.kind == Piece.Kind.STATION and not node.station_name.is_empty():
					if not result.has(node.station_name):
						result[node.station_name] = scene
		room.free()
	return result

func has_station(station: String) -> bool:
	return station_scenes().has(station)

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
	var stations := {}
	var enemies: Array = Content.read_json("res://content/enemies.json").get("enemies", [])
	var customers: Array = Content.read_json("res://content/customers.json").get("customers", [])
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
			var objects := {}
			for piece in street.find_children("*", "Node2D", true, false):
				if not piece is Piece: continue
				if piece.kind == Piece.Kind.STATION:
					if piece.station_name.is_empty() or stations.has(piece.station_name):
						issues.append("出站站点为空或重复：" + str(piece.station_name))
					stations[piece.station_name] = true
				var issue := placement_issue(street, piece, objects, enemies, customers)
				if not issue.is_empty(): issues.append(issue)
		node.free()
	for pair_id in pairs:
		var pair: Array = pairs[pair_id]
		if pair.size() != 2:
			issues.append("连接 %s 需要两端，实际为 %d 端。" % [pair_id, pair.size()])
		elif (not pair[0][1].is_empty() and pair[0][1] != pair[1][0]) or (not pair[1][1].is_empty() and pair[1][1] != pair[0][0]):
			issues.append("连接 %s 的指定目标不匹配。" % pair_id)
	return issues

func placement_issue(street: Node2D, piece: Piece, objects: Dictionary, enemies: Array, customers: Array) -> String:
	var path := "%s / %s" % [street.display_name, street.get_path_to(piece)]
	match piece.kind:
		Piece.Kind.ENEMY:
			if not enemies.any(func(definition): return definition.id == piece.enemy_id):
				return path + " 的怪物编号未登记。"
			if not piece.has_node("Hitbox/Shape"):
				return path + " 缺少命中区。"
		Piece.Kind.NPC:
			if not customers.any(func(definition): return definition.id == piece.customer_id):
				return path + " 的顾客编号未登记。"
			if not piece.has_node("Interaction/Shape"):
				return path + " 缺少交互区。"
		Piece.Kind.PICKUP, Piece.Kind.CABINET:
			if not piece.has_node("Interaction/Shape"):
				return path + " 缺少交互区。"
			var choices := piece.loot_weights.keys()
			if choices.is_empty() and piece.kind == Piece.Kind.PICKUP:
				choices.append(piece.item_kind)
			for item in choices:
				if Items.definition(item).is_empty(): return path + " 引用了未知物品：" + item
		_: pass
	if not piece.stable_id.is_empty() and piece.kind in [Piece.Kind.ENEMY, Piece.Kind.PICKUP, Piece.Kind.CABINET, Piece.Kind.VEHICLE]:
		var room := piece.get_parent()
		while room != street and not room is Street:
			room = room.get_parent()
		var key := str(street.get_path_to(room)) + "/" + piece.stable_id
		if objects.has(key): return path + " 重复使用物件 ID：" + piece.stable_id
		objects[key] = true
	return ""

func validate_connections() -> void:
	var issues := issues()
	if issues.is_empty():
		print("街道检查通过：%d 张街道。" % streets.size())
	else:
		for issue in issues: push_warning(issue)
