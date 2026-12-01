@tool
extends Sprite2D

@export_enum("装饰", "障碍", "切换点", "建筑", "站口", "汽车", "物资") var kind := 0:
	set(value):
		kind = value
		queue_redraw()
@export var element_id := ""
@export var display_name := ""
@export_enum("后景", "中景", "前景") var layer := 1
@export_range(0, 3, 0.05) var parallax := 1.0
@export_range(0, 1000) var collision_width := 0.0
@export var collision_offset := 0.0
@export_range(4, 400) var reach := 43.0
@export var landing_offset := 52.0
@export var door_offset := 0.0
@export var pair_id := ""
@export var target_street_id := ""
@export var station_name := ""
@export var prompt_image: Texture2D
@export var preserve_legacy_style := false
@export var building_width := 0.0
@export var interior_texture: Texture2D
@export var door_texture: Texture2D
@export_range(1, 8) var floors := 1
@export var loot_item := "water"
@export var loot_floor := 0
@export_range(0, 1, 0.01) var loot_chance := 1.0

func _validate_property(property: Dictionary) -> void:
	if property.name != "station_name":
		return
	var network: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/network_map.json"))
	if network is Dictionary and network.get("stations") is Dictionary:
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = "," + ",".join(network.stations.keys())

func _draw() -> void:
	if Engine.is_editor_hint() and kind in [1, 2, 3, 4]:
		if not is_zero_approx(global_transform.determinant()):
			draw_set_transform_matrix(global_transform.affine_inverse() * Transform2D(0, global_position))
		var point := door_offset if kind == 3 else 0.0
		draw_rect(Rect2(point - reach, -48, reach * 2, 48), Color.CORNFLOWER_BLUE, false, 2.0)
		var width := edit_collision_width()
		if width > 0:
			draw_rect(Rect2(collision_offset - width / 2, -14, width, 14), Color.INDIAN_RED, false, 2.0)
		if kind in [2, 3]:
			draw_circle(Vector2(landing_offset, 7), 4, Color.PALE_GREEN)

func default_collision_width() -> float:
	return (building_width if building_width > 0 else maxf(64, get_rect().size.x * absf(scale.x))) if kind == 3 else 0.0

func edit_collision_width() -> float:
	return collision_width if collision_width > 0 else default_collision_width()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and is_visible_in_tree():
		queue_redraw()
