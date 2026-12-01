@tool
extends Node2D

@export var street_id := "street_new"
@export var display_name := "新街道"
@export var legacy_row := -1
@export var underground := false
@export var minimap_position := Vector2i.ZERO
@export_range(256, 12800) var length_px := 1680
@export var start_x := 0
@export_group("镜头")
@export_range(0, 3840) var view_width := 0
@export var use_camera_bounds := false
@export var camera_bounds := Vector2(0, 400)
@export_range(0, 400) var dead_zone := 48.0
@export_range(1, 30) var follow_speed := 8.0

func _draw() -> void:
	if Engine.is_editor_hint():
		var width := view_width if view_width > 0 else 1280
		var left := camera_bounds.x if use_camera_bounds else float(start_x)
		draw_rect(Rect2(left, -416, width, 720), Color.CORNFLOWER_BLUE, false, 2.0)
		draw_line(Vector2(start_x, 0), Vector2(start_x + length_px, 0), Color.GRAY, 2.0)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and is_visible_in_tree():
		queue_redraw()
