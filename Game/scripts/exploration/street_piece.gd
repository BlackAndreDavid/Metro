@tool
extends Node2D

const EnemyView = preload("res://scripts/exploration/enemy_view.gd")
const Content = preload("res://scripts/content/content_registry.gd")

enum Kind { DECORATION, LINK, STATION, BUILDING, GARAGE_ENTRY, GARAGE_EXIT, VEHICLE, PICKUP, OBSTACLE, INTERIOR_EXIT, CABINET, ENEMY, NPC }
@export var kind: Kind = Kind.DECORATION:
	set(value):
		kind = value
		notify_property_list_changed()
@export var title := ""
@export var stable_id := ""
@export var pair_id := ""
@export var other_street_id := ""
@export var link_prompt := ""
@export_node_path("Marker2D") var exit_landing: NodePath
@export var station_name := ""
@export_multiline var station_message := "从这里返回车厢？"
@export var station_picture: Texture2D
@export_node_path("Node2D") var garage_path: NodePath
@export var item_kind := "water"
@export_range(0.0, 1.0, 0.01) var spawn_chance := 1.0
@export_range(1, 16) var loot_rolls := 1
@export var loot_weights: Dictionary[String, float] = {}
@export var enemy_id := "mutant_rat"
@export_enum("朝左:-1", "朝右:1") var initial_facing := -1
@export var customer_id := "mechanic"
@export var interior_walk := Vector2(-350, 350)
@export var room_light := true
@export var preview_interior := false:
	set(value):
		preview_interior = value
		if Engine.is_editor_hint() and is_node_ready(): show_interior(value)

var enemy_art_origin := Vector2.ZERO
var enemy_start_flip := false
var enemy_indicator: EnemyView

static func destination_label(destination: String) -> String:
	return "前往" + destination

func attach_enemy(enemy: RefCounted, font: Font) -> void:
	var art := get_node_or_null("Art") as Sprite2D
	if art != null:
		enemy_art_origin = art.position
		enemy_start_flip = art.flip_h
	enemy_indicator = EnemyView.new()
	enemy_indicator.enemy = enemy
	enemy_indicator.font = font
	enemy_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(enemy_indicator)
	update_enemy_art(enemy, 0.0)

func update_enemy_art(enemy: RefCounted, distance: float) -> void:
	var art := get_node_or_null("Art") as Sprite2D
	if art != null:
		art.position = enemy_art_origin + Vector2(distance, -enemy.attack_jump())
		art.flip_h = enemy_start_flip != ((enemy.facing > 0) == bool(enemy.sprite().get("faces_left", true)))
		var moving: bool = enemy.action.ends_with("move") or enemy.action == "pounce"
		art.frame = int(enemy.animation_clock * float(enemy.sprite().get("fps", 8))) % (art.hframes * art.vframes) if moving else 0
	enemy_indicator.position.x = distance
	enemy_indicator.queue_redraw()

func _ready() -> void:
	if kind == Kind.BUILDING:
		show_interior(Engine.is_editor_hint() and preview_interior)

func show_interior(value: bool) -> void:
	var exterior := get_node_or_null("Exterior") as Node2D
	var interior := get_node_or_null("Interior") as Node2D
	if exterior != null: exterior.visible = not value
	if interior != null: interior.visible = value

func _validate_property(property: Dictionary) -> void:
	if property.name == "station_name":
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/network_map.json"))
		if data is Dictionary and data.get("stations") is Dictionary:
			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = ",".join(PackedStringArray(data.stations.keys()))
	var catalogs := {"enemy_id": ["enemies", "enemies", enemy_id], "customer_id": ["customers", "customers", customer_id]}
	if catalogs.has(property.name):
		var catalog: Array = catalogs[property.name]
		var entries: Array = Content.read_json("res://content/%s.json" % catalog[0]).get(catalog[1], [])
		var ids := PackedStringArray(entries.map(func(entry): return entry.id))
		if not ids.has(catalog[2]): ids.append(catalog[2])
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(ids)
	var kinds := {"pair_id": [Kind.LINK], "other_street_id": [Kind.LINK], "link_prompt": [Kind.LINK], "exit_landing": [Kind.GARAGE_EXIT],
		"station_name": [Kind.STATION], "station_message": [Kind.STATION], "station_picture": [Kind.STATION],
		"garage_path": [Kind.GARAGE_ENTRY], "item_kind": [Kind.PICKUP], "spawn_chance": [Kind.PICKUP, Kind.CABINET],
		"loot_rolls": [Kind.PICKUP, Kind.CABINET], "loot_weights": [Kind.PICKUP, Kind.CABINET],
		"enemy_id": [Kind.ENEMY], "initial_facing": [Kind.ENEMY], "customer_id": [Kind.NPC],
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

func arrival(in_room: Node2D, marker_name: String = "Arrival") -> Vector2:
	var marker := get_node_or_null(marker_name) as Marker2D
	return in_room.to_local(marker.global_position if marker != null else global_position)

func label_text() -> String:
	return title if not title.is_empty() else str(name)
