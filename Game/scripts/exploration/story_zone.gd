@tool
extends Node2D
## 放到要触发的街道根节点下，覆盖地面范围。事件名与剧情编辑器的入口一致。
@export var event_name := "ruins"
@export var radius := 140.0:
	set(value):
		radius = maxf(1, value)
		queue_redraw()
@export var require_interact := false
@export var interaction_caption := "查看"

func _ready() -> void:
	if not Engine.is_editor_hint(): add_to_group("metro_story_zones")

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(Rect2(-radius, -210, radius * 2, 210), Color(1, 0.7, 0.2, 0.23))
		draw_line(Vector2(-radius, 0), Vector2(radius, 0), Color.ORANGE, 4.0)
