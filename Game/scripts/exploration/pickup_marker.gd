@tool
extends Sprite2D
## 拾取范围由父节点管理。只在共享资源中修改闪光的外观。
var style := preload("res://resources/pickup_marker.tres")

func _ready() -> void:
	if not style.changed.is_connected(_apply_style):
		style.changed.connect(_apply_style)
	_apply_style()

func _apply_style() -> void:
	texture = style.texture
	if texture != null and texture.get_width() > 0 and texture.get_height() > 0:
		scale = style.display_size() / texture.get_size()
		offset.y = -texture.get_height() * 0.5
	self_modulate.a = 1.0
	set_process(not Engine.is_editor_hint())

func _process(_delta: float) -> void:
	self_modulate.a = style.opacity()
