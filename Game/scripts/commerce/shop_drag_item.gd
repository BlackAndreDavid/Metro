extends Control
## Draggable item card inside the 3840x2160 PSD trade interface (shop shelf or locker grid).

var controller: Control
var payload: Dictionary = {}
var item_texture: Texture2D
var item_name_text := ""
var price_text := ""
var cell_span := Vector2i.ONE
var selectable := true
var is_buy_side := false
var rotated := false
var mirrored := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG if selectable else Control.CURSOR_ARROW
	mouse_entered.connect(func():
		if controller != null:
			controller.on_item_hover(self, true)
	)
	mouse_exited.connect(func():
		if controller != null:
			controller.on_item_hover(self, false)
	)


func _get_drag_data(_at: Vector2) -> Variant:
	if not selectable or controller == null or controller.is_animating():
		return null
	if not controller.can_drag_payload(payload):
		return null
	var preview := Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prev_w := clampf(float(cell_span.x) * 58.0, 56.0, 170.0)
	var prev_h := clampf(float(cell_span.y) * 58.0, 56.0, 120.0)
	var bg := Panel.new()
	bg.size = Vector2(prev_w + 12.0, prev_h + 12.0)
	bg.position = -bg.size * 0.5
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("90524fcc") if is_buy_side else Color("41639ccc")
	sb.border_color = Color("4e6399") if is_buy_side else Color("815450")
	sb.set_border_width_all(2)
	bg.add_theme_stylebox_override("panel", sb)
	preview.add_child(bg)
	if item_texture != null:
		var tr := TextureRect.new()
		tr.texture = item_texture
		tr.position = Vector2(6, 6)
		tr.size = Vector2(prev_w, prev_h)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(tr)
	set_drag_preview(preview)
	return payload.duplicate(true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if not selectable and controller != null and payload.get("source", "") == "locker":
			controller.set_status("本站不收购%s或今日收购额度已满。" % item_name_text)
			accept_event()
