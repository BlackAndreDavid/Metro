@tool
extends Node2D

# These values are serialized in existing street and palette scenes.
enum Kind { DECORATION, LINK, STATION, BUILDING, GARAGE_ENTRY, GARAGE_EXIT, VEHICLE, PICKUP, OBSTACLE, INTERIOR_EXIT, CABINET = 10, ENEMY = 11, NPC = 12 }
const Highlight = preload("res://scenes/items/highlightable_item.tscn")
const OUTLINE_WIDTH := 3.0
const OUTLINE_WAVE_AMPLITUDE := 0.20
const OUTLINE_PADDING := 4
const BUILDING_OUTLINE_WIDTH := 4.0
const BUILDING_OUTLINE_WAVE_AMPLITUDE := 1.0
const BUILDING_OUTLINE_PADDING := 6
const FRONT_ARROW = preload("res://assets/textures/authored/street/link_front.png")
const BACK_ARROW = preload("res://assets/textures/authored/street/link_back.png")
@export var kind: Kind = Kind.DECORATION:
	set(value):
		kind = value
		if kind == Kind.VEHICLE and vehicle_parts.is_empty():
			vehicle_parts = preload("res://scripts/auto_repair.gd").DEFAULT_PARTS.duplicate()
		notify_property_list_changed()
@export var title := ""
## 新周期须填写同一房间内唯一的稳定编号。原有规则仍允许留空。
@export var stable_id := "":
	set(value):
		stable_id = value
		update_configuration_warnings()
@export var pair_id := ""
@export var other_street_id := ""
@export var link_prompt := ""
## 朝向作为此部件的默认美术方向。游戏按两端小地图坐标确定实际方向。
@export var link_art_direction := Vector2i.UP
@export_node_path("Marker2D") var exit_landing: NodePath
@export var station_name := ""
@export_multiline var station_message := "从这里返回车厢？"
@export var station_picture: Texture2D
@export_node_path("Node2D") var garage_path: NodePath
## 拾取后放入背包的物品 ID，对应物品表 G 列。所有地面物品共用拾取光标。
@export var item_kind := "water"
## 只在对应的 pickup/物品ID 剧情可以播放时生成。
@export var story_pickup := false
@export_range(0.0, 1.0, 0.01) var spawn_chance := 1.0
@export_enum("原有规则", "每日", "每次出发", "一次性") var refresh_policy := 0:
	set(value):
		refresh_policy = value
		notify_property_list_changed()
		update_configuration_warnings()
@export_enum("拾取成功", "成功回收", "任务完成") var once_condition := 0:
	set(value):
		once_condition = value
		notify_property_list_changed()
		update_configuration_warnings()
## 对应 mark_story() 使用的标记，不加 plot/ 前缀。
@export var completion_flag := "":
	set(value):
		completion_flag = value
		update_configuration_warnings()
## 可选，满足该剧情标记才允许拾取。
@export var required_flag := ""
@export_range(1, 16) var loot_rolls := 1
@export var loot_weights: Dictionary[String, float] = {}
## 单辆汽车各零件的初始数量。设为 0 可放置已缺件的车。
@export var vehicle_parts: Dictionary = {}
## 地面物资按所在街区的辐射等级抽取。剧情拾取物始终使用固定物品。
@export var special_loot := false
@export_range(0, 100, 0.1) var red_low := 0.0
@export_range(0, 100, 0.1) var red_medium := 3.0
@export_range(0, 100, 0.1) var red_high := 20.0
@export var red_weights: Dictionary[String, float] = {"powercore": 1.0, "controller": 1.0}
@export var enemy_id := "mutant_rat"
@export_enum("朝左:-1", "朝右:1") var initial_facing := -1
@export var character_id := "mechanic"
@export var interior_walk := Vector2(-350, 350)
@export var room_light := true
## 可指定单独的门或把手作为描边对象。默认使用 Art。
@export_node_path("Sprite2D") var highlight_art: NodePath
@export var preview_interior := false:
	set(value):
		preview_interior = value
		if Engine.is_editor_hint() and is_node_ready(): show_interior(value)
var outline: Control
var outline_texture: Texture2D
var exterior_opacity := 1.0

static func destination_label(destination: String) -> String:
	return "前往" + destination

func _ready() -> void:
	if kind == Kind.BUILDING:
		var exterior := get_node_or_null("Exterior") as Node2D
		if exterior != null:
			exterior_opacity = exterior.modulate.a
		show_interior(Engine.is_editor_hint() and preview_interior)

func show_interior(value: bool) -> void:
	var exterior := get_node_or_null("Exterior") as Node2D
	var interior := get_node_or_null("Interior") as Node2D
	if exterior != null:
		exterior.modulate.a = exterior_opacity * (0.8 if value else 1.0)
	if interior != null: interior.visible = value

static func direction_to_cell(source: Vector2i, target: Vector2i) -> Vector2i:
	var delta := target - source
	if absi(delta.y) >= absi(delta.x):
		return Vector2i(0, signi(delta.y))
	return Vector2i(signi(delta.x), 0)

func apply_link_direction(direction: Vector2i) -> void:
	var art := get_node_or_null("Art") as Sprite2D
	if direction == Vector2i.ZERO or direction == link_art_direction or art == null or art.texture == null:
		return
	var center := art.transform * art.get_rect().get_center()
	var rotation_delta := Vector2(link_art_direction).angle_to(Vector2(direction))
	if art.texture in [FRONT_ARROW, BACK_ARROW]:
		# Use the existing rear silhouette for down, and the front silhouette for the other directions.
		var old_base := Vector2.DOWN if art.texture == BACK_ARROW else Vector2.UP
		art.texture = BACK_ARROW if direction == Vector2i.DOWN else FRONT_ARROW
		var new_base := Vector2.DOWN if art.texture == BACK_ARROW else Vector2.UP
		rotation_delta += new_base.angle_to(old_base)
	art.rotation += wrapf(rotation_delta, -PI, PI)
	art.position += center - art.transform * art.get_rect().get_center()

const Items = preload("res://scripts/items/item_catalog.gd")
const Refresh = preload("res://scripts/exploration/loot_refresh.gd")

func loot_error() -> String:
	if kind not in [Kind.PICKUP, Kind.CABINET]: return ""
	if not is_finite(spawn_chance) or spawn_chance < 0 or spawn_chance > 1: return "出现概率须在 0 到 1 之间。"
	if refresh_policy not in range(4) or once_condition not in range(3): return "无效的刷新周期或完成条件。"
	if refresh_policy != Refresh.Cycle.LEGACY:
		if stable_id.strip_edges().is_empty() or "/" in stable_id or stable_id == "..": return "请填写不含斜线的唯一稳定编号。"
		if refresh_policy == Refresh.Cycle.ONCE and once_condition == Refresh.Finish.QUEST and completion_flag.strip_edges().is_empty():
			return "一次性任务点缺少完成标记。"
	if kind == Kind.PICKUP and refresh_policy != Refresh.Cycle.LEGACY and not special_loot and Items.definition(item_kind).is_empty():
		return "固定物品 ID 无效：" + item_kind
	if kind == Kind.PICKUP and Items.reserved(item_kind):
		var id := Items.runtime_id(item_kind)
		if Items.permits.has(id): return "凭证只能由签发入口发放。"
		if not Items.permits.has(Items.definition(id).get("required_permit")): return "管制物品的许可 ID 无效。"
		if special_loot or story_pickup or spawn_chance != 1.0 or refresh_policy != Refresh.Cycle.ONCE or once_condition != Refresh.Finish.RETURNED:
			return "管制物品必须是 100% 固定点，选择一次性、成功回收，关闭按辐射抽取和剧情拾取。"
	if kind == Kind.CABINET or special_loot:
		for id in loot_weights.keys() + red_weights.keys():
			if Items.reserved(id): return "管制物品和许可不能进入抽取池：" + id
	return ""

func loot_room() -> Node:
	var node := get_parent()
	while node != null and not node.has_method("identity"): node = node.get_parent()
	return node

func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	var problem := loot_error()
	if not problem.is_empty(): warnings.append(problem)
	if kind in [Kind.PICKUP, Kind.CABINET] and refresh_policy != 0 and not stable_id.is_empty():
		var room := loot_room()
		if room != null:
			for other in room.find_children("*", "Node2D", true, false):
				if other != self and other.has_method("loot_room") and other.loot_room() == room and other.stable_id == stable_id:
					warnings.append("稳定编号重复：" + stable_id + " / " + str(room.get_path_to(other)))
					break
	return warnings

func _validate_property(property: Dictionary) -> void:
	if property.name in ["refresh_policy", "once_condition", "completion_flag", "required_flag"]:
		if kind not in [Kind.PICKUP, Kind.CABINET] or (property.name in ["once_condition", "completion_flag"] and refresh_policy != Refresh.Cycle.ONCE) or (property.name == "completion_flag" and once_condition != Refresh.Finish.QUEST):
			property.usage = PROPERTY_USAGE_STORAGE
		return
	if property.name == "item_kind" and kind == Kind.PICKUP:
		var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/items.json"))
		var ids := PackedStringArray()
		if catalog is Dictionary:
			for item in catalog.get("items", []):
				if not item.get("deleted", false): ids.append(item.get("runtime_id", item.id))
		if not ids.is_empty():
			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = ",".join(ids)
	if property.name == "station_name" and kind == Kind.STATION:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/network_map.json"))
		if data is Dictionary and data.get("stations") is Dictionary:
			property.hint = PROPERTY_HINT_ENUM
			var stations := PackedStringArray(data.stations.keys())
			for closed in preload("res://content/line_availability.tres").closed_stations:
				stations.erase(closed)
			property.hint_string = ",".join(stations)
	var kinds := {"pair_id": [Kind.LINK], "other_street_id": [Kind.LINK], "link_prompt": [Kind.LINK], "link_art_direction": [Kind.LINK], "exit_landing": [Kind.GARAGE_EXIT],
		"station_name": [Kind.STATION], "station_message": [Kind.STATION], "station_picture": [Kind.STATION],
		"garage_path": [Kind.GARAGE_ENTRY], "item_kind": [Kind.PICKUP], "spawn_chance": [Kind.PICKUP, Kind.CABINET],
		"story_pickup": [Kind.PICKUP], "vehicle_parts": [Kind.VEHICLE],
		"special_loot": [Kind.PICKUP], "red_low": [Kind.PICKUP], "red_medium": [Kind.PICKUP],
		"red_high": [Kind.PICKUP], "red_weights": [Kind.PICKUP],
		"loot_rolls": [Kind.PICKUP, Kind.CABINET], "loot_weights": [Kind.PICKUP, Kind.CABINET],
		"enemy_id": [Kind.ENEMY], "initial_facing": [Kind.ENEMY], "character_id": [Kind.NPC],
		"interior_walk": [Kind.BUILDING], "room_light": [Kind.BUILDING], "preview_interior": [Kind.BUILDING]}
	if kinds.has(property.name) and kind not in kinds[property.name]:
		property.usage = PROPERTY_USAGE_STORAGE

func area_bounds(in_room: Node2D, path: String) -> Rect2:
	var node := get_node_or_null(path) as CollisionShape2D
	if not is_instance_valid(node) or node.disabled or node.shape == null:
		return Rect2()
	var shape_rect := node.shape.get_rect()
	var transform := in_room.global_transform.affine_inverse() * node.global_transform
	return transform * shape_rect

func set_interaction_highlighted(shown: bool) -> void:
	if not shown:
		if is_instance_valid(outline):
			outline.set_highlighted(false)
			outline.hide()
		return
	var sprite := get_node_or_null(highlight_art if not highlight_art.is_empty() else NodePath("Art")) as Sprite2D
	if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
		set_interaction_highlighted(false)
		return
	if outline == null:
		outline = Highlight.instantiate()
		outline.name = "InteractionOutline"
		sprite.add_child(outline)
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outline.focus_mode = Control.FOCUS_NONE
		outline.show_behind_parent = true
		outline.automatic_hover = false
		outline.show_function_label = false
		outline.visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var building_door := kind == Kind.BUILDING
	var gutter := BUILDING_OUTLINE_PADDING if building_door else OUTLINE_PADDING
	if sprite.texture != outline_texture:
		outline_texture = sprite.texture
		outline.set_item(outline_texture, "", null, gutter)
		outline.visual.material.set_shader_parameter("outline_only", true)
		outline.visual.material.set_shader_parameter("outline_width",
			BUILDING_OUTLINE_WIDTH if building_door else OUTLINE_WIDTH)
		outline.visual.material.set_shader_parameter("outline_wave_amplitude",
			BUILDING_OUTLINE_WAVE_AMPLITUDE if building_door else OUTLINE_WAVE_AMPLITUDE)
		outline.visual.material.set_shader_parameter("outline_staggered_waves", building_door)
	var rect := sprite.get_rect()
	var padding := rect.size / outline_texture.get_size() * gutter
	outline.position = rect.position - padding
	outline.size = rect.size + padding * 2.0
	outline.visual.flip_h = sprite.flip_h
	outline.visual.flip_v = sprite.flip_v
	outline.show()
	outline.set_highlighted(true)

func arrival(in_room: Node2D, marker_name: String = "Arrival") -> Vector2:
	var marker := get_node_or_null(marker_name) as Marker2D
	return in_room.to_local(marker.global_position if marker != null else global_position)

func label_text() -> String:
	return title if not title.is_empty() else str(name)
