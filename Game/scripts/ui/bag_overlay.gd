extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent carriage-bag.psd overlay (ONLY bag group above the live carriage!).

signal closed

const GridScript = preload("res://scripts/ui/draggable_locker_grid.gd")
const TEX_DIR := "res://assets/textures/ui_bag/"
const LAYOUT_PATH := "res://content/bag_psd_layout.json"

var home: Control
var state: RefCounted
var _layout: Dictionary = {}
var _grid: Control
var _hover_cap: Label


func configure(owner_home: Control) -> void:
	home = owner_home
	state = owner_home.state
	_layout = Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)

	var wb := Helper.rect_from(_layout.get("window_bg", [2086, 352, 1308, 1019]))
	add_tex(r, "WindowBg", TEX_DIR + "bag_window_bg.png", wb)
	var nb := Helper.rect_from(_layout.get("name_badge", [2141, 334, 343, 130]))
	add_tex(r, "NameBadge", TEX_DIR + "bag_name_badge.png", nb)
	add_lbl(r, "Title", "背包", Rect2(2153, 346, 319, 106), "Medium", 60.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var origin: Array = _layout.get("grid_origin", [2196, 540])
	var cols: int = int(_layout.get("display_cols", 6))
	var rows: int = int(_layout.get("display_rows", 4))
	var cs: int = int(_layout.get("cell_size", 180))

	_grid = GridScript.new()
	_grid.name = "BagGrid"
	_grid.position = Vector2(float(origin[0]), float(origin[1]))
	_grid.grid_cols = cols
	_grid.grid_rows = rows
	_grid.setup(state, "bag", Vector2(cols * cs, rows * cs), load(TEX_DIR + "cell_unlocked.png") as Texture2D, load(TEX_DIR + "cell_locked.png") as Texture2D, cs)
	_grid.item_hovered.connect(_on_item_hover)
	_grid.item_dropped.connect(_on_item_drop)
	r.add_child(_grid)

	_hover_cap = add_lbl(r, "HoverCaption", "", Rect2(0, 0, 360, 48), "Medium", 36.0, 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_hover_cap.visible = false
	_hover_cap.add_theme_color_override("font_outline_color", Color(0.10, 0.09, 0.14, 0.90))
	_hover_cap.add_theme_constant_override("outline_size", 6)

	var close_r := Rect2(wb.end.x - 160, wb.position.y + 18, 128, 68)
	var clbl := add_lbl(r, "CloseLabel", "关闭", close_r, "Medium", 36.0, 25, Color("342b44"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "CloseBtn", close_r, func(): closed.emit(), [clbl])


func _on_item_hover(entry: Dictionary, card_rect: Rect2, entered: bool) -> void:
	if entered and not entry.is_empty():
		_hover_cap.text = state.item_name(str(entry.kind))
		_hover_cap.position = _grid.position + card_rect.position + Vector2(card_rect.size.x * 0.5 - 180.0, -48.0)
		_hover_cap.visible = true
	else:
		_hover_cap.visible = false


func _on_item_drop(payload: Dictionary, target: String, cell: Vector2i) -> void:
	var sel := {"source": str(payload.source), "id": int(payload.id), "rotated": bool(payload.get("rotated", false)), "mirrored": bool(payload.get("mirrored", false))}
	if state.place(sel, target, cell):
		_grid.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	if _grid != null:
		_grid.refresh()
