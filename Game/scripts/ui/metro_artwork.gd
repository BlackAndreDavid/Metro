extends RefCounted
## Shared visual backdrop; all text and controls remain live UI nodes.
static func add_to(parent: Control) -> void:
	var art := TextureRect.new()
	art.name = "MetroArtwork"
	art.texture = preload("res://assets/textures/ui_1210/preparation_background.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.move_child(art, 0)
	var shade := ColorRect.new()
	shade.name = "MetroArtworkShade"
	shade.color = Color(0.025, 0.02, 0.05, 0.68)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.move_child(shade, 1)
