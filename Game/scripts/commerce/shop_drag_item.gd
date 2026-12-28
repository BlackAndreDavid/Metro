extends Control
## Draggable item card inside the 3840x2160 PSD trade interface (shop shelf or locker grid).

const Helper = preload("res://scripts/ui/psd_ui_helper.gd")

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


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END: Helper.finish_item_drag(self)


func _get_drag_data(at: Vector2) -> Variant:
	if not selectable or controller == null or controller.is_animating():
		return null
	if not controller.can_drag_payload(payload):
		return null
	controller.on_item_hover(self, false)
	Helper.start_item_drag(self, at)
	return payload.duplicate(true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if not selectable and controller != null and payload.get("source", "") in ["locker", "bag"]:
			controller.set_status("本站不收购%s或今日收购额度已满。" % item_name_text)
			accept_event()
