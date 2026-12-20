@tool
extends Node2D
## One editable room. Its scene UID is the identity unless an explicit ID is set.

@export var display_name := "街道"
@export var street_id := ""
@export var minimap_cell := Vector2i.ZERO
@export var walk_range := Vector2(24, 2040)
@export var floor_y := 874.0
@export var daylight := true
## 街道和地库都允许时，独立出勤可在地库与钼钼初遇。
@export var allow_momo_meeting := true
@export_range(320, 3200, 1) var view_width := 1800.0:
	set(value):
		view_width = value
		queue_redraw()
@export var camera_limits := Vector2(0, 2066)
@export var camera_center_y := 540.0:
	set(value):
		camera_center_y = value
		queue_redraw()
## Keep the player on the screen's horizontal centerline within Camera Limits.
@export var center_player_horizontally := true
@export_range(0, 800, 1) var camera_dead_zone := 135.0
@export_range(0.5, 30, 0.1) var camera_response := 5.0
@export var camera_ease: Curve
@export var rear_scroll := 0.55
@export var middle_scroll := 1.0
@export var front_scroll := 1.23
@export var rear_offset := Vector2.ZERO
@export var middle_offset := Vector2.ZERO
@export var front_offset := Vector2.ZERO

func identity() -> String:
	if not street_id.is_empty():
		return street_id
	var uid := ResourceLoader.get_resource_uid(scene_file_path)
	return ResourceUID.id_to_text(uid) if uid != ResourceUID.INVALID_ID else scene_file_path

func spawn() -> Vector2:
	var marker := get_node_or_null("Spawn") as Marker2D
	return marker.position if marker != null else Vector2(walk_range.x + 30.0, floor_y)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var preview_size := Vector2(view_width, view_width * 9.0 / 16.0)
	var center := Vector2(spawn().x, camera_center_y)
	center.x = clampf(center.x, camera_limits.x + view_width / 2.0, maxf(camera_limits.x + view_width / 2.0, camera_limits.y - view_width / 2.0))
	draw_rect(Rect2(center - preview_size / 2.0, preview_size), Color("20a7d8"), false, 4.0)
	draw_line(Vector2(walk_range.x, floor_y), Vector2(walk_range.y, floor_y), Color("60b48c"), 3.0)
