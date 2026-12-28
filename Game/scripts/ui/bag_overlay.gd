extends "res://scripts/ui/psd_viewport_ui.gd"

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## Bag-only view and shared transfer controls for the combined locker view.

signal closed

const GridScript = preload("res://scripts/ui/draggable_locker_grid.gd")
const BAG_ART := "res://assets/textures/ui_bag/"
const BAG_LAYOUT := "res://content/bag_psd_layout.json"

var home: Control
var state: RefCounted
var _grids: Array[Control] = []
var _hover_cap: Label


func configure(owner_home: Control) -> void:
	add_to_group("item_sheet_views")
	home = owner_home
	state = owner_home.state
	var r := build_viewport(true)
	_build_panels(r)
	_hover_cap = add_lbl(r, "HoverCaption", "", Rect2(0, 0, 1120, 110), "Medium", 42, 0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_hover_cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("191d29ed")
	bg.set_corner_radius_all(14)
	bg.set_content_margin_all(18)
	_hover_cap.add_theme_stylebox_override("normal", bg)
	_hover_cap.z_index = 12
	_hover_cap.hide()
	_hover_cap.add_theme_color_override("font_outline_color", Color("211e2d"))
	_hover_cap.add_theme_constant_override("outline_size", 8)


func _build_panels(r: Control) -> void:
	_add_bag(r)


func _add_bag(r: Control, left: float = -1) -> void:
	var layout := Helper.load_json(BAG_LAYOUT)
	var window := Helper.rect_from(layout.window_bg)
	var shift := Vector2(left - window.position.x if left >= 0 else 0.0, 0)
	window.position += shift
	var badge := Helper.rect_from(layout.name_badge)
	badge.position += shift
	add_tex(r, "BagWindow", BAG_ART + "bag_window_bg.png", window)
	add_tex(r, "BagBadge", BAG_ART + "bag_name_badge.png", badge)
	add_lbl(r, "BagTitle", "背包", badge, "Medium", 60, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var start := Vector2(layout.grid_origin[0], layout.grid_origin[1]) + shift
	var dimensions := Vector2i(layout.display_cols, layout.display_rows)
	_add_grid(r, "bag", start, dimensions, int(layout.cell_size), BAG_ART + "cell_unlocked.png", load(BAG_ART + "cell_locked.png"))

	add_panel_close(r, window, func(): closed.emit())

	if _grids.size() == 1:
		var open := Rect2(badge.end.x + 25, badge.position.y + 16, 355, 90)
		add_tex(r, "OpenLockerBg", "res://assets/textures/ui_locker/sort_btn.png", open)
		add_lbl(r, "OpenLockerText", "打开储物柜", open, "Medium", 43, 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		Helper.make_invisible_btn(r, "OpenLocker", open, home.show_locker)


func _add_grid(r: Control, target: String, start: Vector2, dimensions: Vector2i, pixels: int, texture: String, locked: Texture2D = null) -> void:
	var grid := GridScript.new()
	grid.name = target.capitalize() + "Grid"
	grid.position = start
	grid.grid_cols = dimensions.x
	grid.grid_rows = dimensions.y
	grid.setup(state, target, Vector2(dimensions * pixels), load(texture), locked, pixels)
	grid.item_hovered.connect(_on_item_hover.bind(grid))
	grid.item_dropped.connect(_on_item_drop)
	grid.quick_transferred.connect(refresh.unbind(1))
	r.add_child(grid)
	_grids.append(grid)


func refresh_item_sheet() -> void:
	_hover_cap.hide()

func _on_item_hover(entry: Dictionary, card: Rect2, entered: bool, grid: Control) -> void:
	_hover_cap.visible = entered
	if entered:
		_hover_cap.text = state.item_hint(str(entry.kind))
		var charge := int(entry.get("charge", entry.get("cell_charge", -1)))
		if charge >= 0: _hover_cap.text += " · %d%%" % charge
		_hover_cap.size = Vector2(1100, 200)
		_hover_cap.size.y = maxf(200, _hover_cap.get_minimum_size().y)
		var origin: Vector2 = grid.position + card.position - grid.get_scroll_offset()
		var above := origin.y - _hover_cap.size.y - 15
		var x := origin.x + (card.size.x - _hover_cap.size.x) / 2
		var y := above if above >= 10 else origin.y + card.size.y + 15
		_hover_cap.position = Vector2(clampf(x, 12, root3840.size.x - _hover_cap.size.x - 12),clampf(y, 12, root3840.size.y - _hover_cap.size.y - 12))


func _on_item_drop(payload: Dictionary, target: String, cell: Vector2i) -> void:
	if state.place(payload, target, cell):
		refresh()
		SoundEvents.play("battery_swap" if target == "battery" or payload.source == "battery" else "item_place_ui")
	else:
		SoundEvents.play("ui_error")

func refresh() -> void:
	_hover_cap.hide()
	for grid in _grids:
		grid.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
