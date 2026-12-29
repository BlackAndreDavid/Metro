extends Control

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## Clipped container grid that supports left-drag panning on empty cells + wheel scrolling,
## while preserving native left-drag of items for cross-container drag-and-drop.

signal item_hovered(entry: Dictionary, card_rect: Rect2, entered: bool)
signal item_dropped(payload: Dictionary, target_container: String, target_cell: Vector2i)
signal item_clicked(container: String, entry: Dictionary)
signal quick_transferred(message: String)

const Helper = preload("res://scripts/ui/psd_ui_helper.gd")

var state: RefCounted
var container_name := "locker"
const GearLayout = preload("res://scripts/ui/equipment_layout.gd")
var _bag_frame: Rect2
var cell_size := 180
var vertical_locker := false
var _split_column := 0
var grid_cols := 12
var grid_rows := 7
var unlocked_cols := 12
var unlocked_rows := 7
var cell_tex: Texture2D
var locked_tex: Texture2D
var show_caption_on_hover := false
var allow_drop := true
var sell_filter_mode := false  # Used in shop.psd to highlight sellable items in blue and dim others
var dim_ids: Array = []

var _content: Control
var _cells_layer: Control
var _sel_layer: Control
var _items_layer: Control
var _scroll_offset := Vector2.ZERO
var _panning := false
var _pan_last := Vector2.ZERO
var _sel_box: ColorRect
var _pointer := Vector2.INF
var _target: Control
var _target_cells: Array[Vector2i] = []
var _target_valid := false


func setup(cabin_state: RefCounted, target: String, view_size: Vector2, tex_cell: Texture2D, tex_locked: Texture2D = null, p_cell_size: int = 180) -> void:
	add_to_group("item_sheet_views")
	add_to_group("cargo_drop_targets")
	state = cabin_state
	container_name = target
	cell_size = p_cell_size
	cell_tex = tex_cell
	locked_tex = tex_locked
	size = view_size
	if target == "bag":
		_bag_frame = Rect2(position, view_size)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_nodes()
	refresh()


func _ensure_nodes() -> void:
	if _content != null:
		return
	_content = Control.new()
	_content.name = "Content"
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_content)

	_cells_layer = Control.new()
	_cells_layer.name = "Cells"
	_cells_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_cells_layer)

	_sel_layer = Control.new()
	_sel_layer.name = "Selection"
	_sel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_sel_layer)

	_sel_box = ColorRect.new()
	_sel_box.visible = false
	_sel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Helper.HARD_LIGHT_SHADER
	mat.set_shader_parameter("fill_color", Color("41639c"))
	mat.set_shader_parameter("border_color", Color("815450"))
	mat.set_shader_parameter("fill_opacity", 0.8)
	mat.set_shader_parameter("border_px", 5.0)
	_sel_box.material = mat
	_sel_layer.add_child(_sel_box)

	_items_layer = Control.new()
	_items_layer.name = "Items"
	_items_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_content.add_child(_items_layer)

	_target = Control.new()
	_target.name = "DropTarget"
	_target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target.draw.connect(_draw_target)
	_target.hide()
	_content.add_child(_target)


# Cut the 12×7 locker between columns, never through an existing item.
# Keep the cut stable while dragging or transferring items within this screen.
func _layout_pages() -> void:
	var occupied_cuts := {}
	for entry in state.entries(container_name):
		var box: Rect2i = state.item_rect(entry)
		for x in range(box.position.x + 1, box.end.x):
			occupied_cuts[x] = true
	if _split_column <= 0 or _split_column >= grid_cols or occupied_cuts.has(_split_column):
		_split_column = grid_cols
		for x in range(1, grid_cols):
			if not occupied_cuts.has(x) and abs(2*x - grid_cols) < abs(2*_split_column - grid_cols):
				_split_column = x
	# If every cut intersects an item, show the intact grid on a single page.
	var widest := maxi(_split_column, grid_cols - _split_column)
	cell_size = maxi(1, floori(minf(size.x / widest, size.y / grid_rows)))

func _page_origin(second: bool) -> Vector2:
	var columns := grid_cols - _split_column if second else _split_column
	var margin := (size - Vector2(columns, grid_rows) * cell_size) * 0.5
	return margin.floor() + (Vector2.DOWN * size.y if second else Vector2.ZERO)

func get_scroll_offset() -> Vector2:
	return _scroll_offset


func set_scroll_offset(off: Vector2) -> void:
	var full_sz := _content.size
	var max_x := maxf(0.0, full_sz.x - size.x)
	var max_y := maxf(0.0, full_sz.y - size.y)
	_scroll_offset = Vector2(clampf(off.x, 0.0, max_x), clampf(off.y, 0.0, max_y))
	if _content != null:
		_content.position = -_scroll_offset
		if is_inside_tree() and get_viewport().gui_is_dragging(): _update_target()


func refresh_item_sheet() -> void:
	_sel_box.hide()
	refresh()

func refresh() -> void:
	if state == null:
		return
	_ensure_nodes()
	var gs: Vector2i = state.grid_size(container_name)
	if container_name == "backpack":
		gs = Vector2i.ONE
	if container_name == "bag" and locked_tex != null:
		var dims := gs if gs.x > 0 and gs.y > 0 else Vector2i(state.SMALL)
		cell_size = floori(minf(_bag_frame.size.x / dims.x, _bag_frame.size.y / dims.y))
		size = Vector2(dims * cell_size)
		position = _bag_frame.get_center() - size / 2
		grid_cols = dims.x
		grid_rows = dims.y
	else:
		grid_cols = gs.x
		grid_rows = gs.y
	unlocked_cols = gs.x
	unlocked_rows = gs.y
	var full_sz := size if container_name == "pocket" else Vector2(gs * cell_size)
	if vertical_locker:
		_layout_pages()
		full_sz = Vector2(size.x, size.y * (2 if _split_column < grid_cols else 1))
	_content.size = full_sz
	_cells_layer.size = full_sz
	_sel_layer.size = full_sz
	_items_layer.size = full_sz
	_target.size = full_sz
	_clear_target()
	set_scroll_offset(_scroll_offset)

	for ch in _cells_layer.get_children():
		_cells_layer.remove_child(ch)
		ch.queue_free()
	for ch in _items_layer.get_children():
		_items_layer.remove_child(ch)
		ch.queue_free()
	_sel_box.visible = false

	for y in range(grid_rows):
		for x in range(grid_cols):
			var tr := TextureRect.new()
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			var is_unlocked := (x < unlocked_cols and y < unlocked_rows)
			tr.texture = cell_tex if (is_unlocked or locked_tex == null) else locked_tex
			tr.position = cell_origin(Vector2i(x, y))
			tr.size = Vector2(cell_size, cell_size)
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_cells_layer.add_child(tr)

	for entry in state.entries(container_name):
		var box: Rect2i = Rect2i(0, 0, 1, 1) if container_name == "backpack" else state.item_rect(entry)
		var card := _GridItemCard.new()
		card.grid = self
		card.entry = entry
		card.name = "%s_%d" % [container_name.capitalize(), int(entry.id)]
		card.position = cell_origin(box.position)
		card.size = Vector2(box.size * cell_size)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_DRAG
		var tex: Texture2D = state.ITEM_DEFINITIONS[entry.kind].texture if state.ITEM_DEFINITIONS.has(entry.kind) else null
		var alpha := 1.0
		if int(entry.id) in dim_ids:
			alpha = 0.28
		elif sell_filter_mode:
			var offer: Dictionary = state.market_offer("demand", entry.kind, state.station, int(entry.get("charge", state.FULL_CHARGE)))
			if offer.is_empty() or int(offer.remaining) <= 0:
				alpha = 0.45
		Helper.rarity_plate(card, Rect2(Vector2.ZERO, card.size), state.rarity_color(entry.kind), alpha)
		if not item_hovered.has_connections(): card.tooltip_text = state.item_hint(entry.kind)
		if entry.kind == "aaa" and not item_hovered.has_connections():
			card.tooltip_text += " · %d%%" % entry.charge
		if entry.get("cell_charge", -1) >= 0 and not item_hovered.has_connections():
			card.tooltip_text += " · %d%%" % entry.cell_charge
		if tex != null:
			var turn: bool = state.Equipment.icon_rotated(container_name, entry.kind, entry.rotated)
			var sp := Helper.make_outlined_sprite(tex, card.size - Vector2(20, 20), turn, bool(entry.get("mirrored", false)), Color.WHITE, 3.0, alpha)
			sp.position += Vector2(10, 10)
			if entry.kind == "old_suit_cell":
				sp.material = null
				sp.modulate = Color("878787")
			card.add_child(sp)
		_items_layer.add_child(card)


func _on_item_hover(entry: Dictionary, card_rect: Rect2, entered: bool) -> void:
	if entered and get_viewport().gui_is_dragging(): return
	if entered:
		_sel_box.position = card_rect.position - Vector2(3, 3)
		_sel_box.size = card_rect.size + Vector2(6, 6)
		if _sel_box.material is ShaderMaterial:
			(_sel_box.material as ShaderMaterial).set_shader_parameter("box_size", _sel_box.size)
		_sel_box.visible = true
	else:
		_sel_box.visible = false
	item_hovered.emit(entry, card_rect, entered)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			var step := Vector2(90, 0) if event.shift_pressed else Vector2(0, 90)
			if get_viewport().gui_is_dragging():
				accept_event()
				return
			if vertical_locker: step = Vector2.DOWN * size.y * event.factor
			set_scroll_offset(_scroll_offset + step * direction)
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_panning = event.pressed
			_pan_last = event.position
			if event.pressed:
				mouse_default_cursor_shape = Control.CURSOR_DRAG
			else:
				mouse_default_cursor_shape = Control.CURSOR_ARROW
			accept_event()
			return
	elif event is InputEventMouseMotion and _panning:
		var delta: Vector2 = event.position - _pan_last
		_pan_last = event.position
		set_scroll_offset(_scroll_offset - delta)
		accept_event()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		# These are the forwarded viewport coordinates, including on button release.
		_pointer = get_global_transform_with_canvas().affine_inverse() * event.position
		if get_viewport().gui_is_dragging():
			_update_target()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_sel_box.hide()
		_update_target()
	elif what == NOTIFICATION_DRAG_END:
		_clear_target()


func cell_origin(cell: Vector2i) -> Vector2:
	if container_name == "pocket": return Vector2(GearLayout.x(cell.x, cell_size), cell.y * cell_size)
	if vertical_locker:
		var second := cell.x >= _split_column
		if second: cell.x -= _split_column
		return _page_origin(second) + Vector2(cell * cell_size)
	return Vector2(cell * cell_size)

func _cell_for(local: Vector2, data: Dictionary) -> Vector2i:
	if container_name == "backpack": return Vector2i.ZERO
	var grab := Vector2i(data.get("grab_cell", Vector2i.ZERO))
	if container_name == "pocket":
		if state.picked(data.source,data.id).get("kind") == "wrench": grab.x = 0
		return Vector2i(GearLayout.column_at(local.x, cell_size, grid_cols) - grab.x, 0)
	var point := local + _scroll_offset
	if vertical_locker:
		var second := point.y >= size.y
		var cell := Vector2i(((point - _page_origin(second)) / cell_size).floor()) - grab
		var columns := grid_cols - _split_column if second else _split_column
		if cell.x < 0 or cell.x >= columns: return Vector2i(-1,-1)
		if second: cell.x += _split_column
		return cell
	return Vector2i((point / cell_size).floor()) - grab

func _can_place(data: Dictionary, origin: Vector2i) -> bool:
	if vertical_locker and origin.x < _split_column:
		var dims: Vector2i = state.footprint(data.kind, data.rotated)
		if origin.x + dims.x > _split_column: return false
	return state.can_place(data, container_name, origin)


func _clear_target() -> void:
	_target_cells.clear()
	_target_valid = false
	if is_instance_valid(_target): _target.hide()


func _update_target() -> void:
	var data: Variant = get_viewport().gui_get_drag_data()
	if not allow_drop or not is_visible_in_tree() or not Rect2(Vector2.ZERO, size).has_point(_pointer) or not (data is Dictionary and data.has("grab_cell")):
		_clear_target()
		return
	var origin := _cell_for(_pointer, data)
	var candidate: Dictionary = state.drop_pose(data, container_name, origin)
	# A successful drop refreshes both grids before Godot ends the native drag.
	if candidate.is_empty():
		_clear_target()
		return
	var cells: Array[Vector2i] = state.item_cells(candidate)
	if container_name == "backpack": cells.assign([Vector2i.ZERO])
	if container_name == "pocket" and origin.x < 0:
		_clear_target()
		return
	var valid := _can_place(data, origin)
	if _target_cells == cells and valid == _target_valid: return
	_target_cells = cells
	_target_valid = valid
	_target.show()
	_target.queue_redraw()


func _draw_target() -> void:
	var color := Color("71ffc3") if _target_valid else Color("ff6876")
	var stroke := maxf(3.0, roundf(cell_size * 0.035))
	var bounds := Rect2i(0, 0, grid_cols, grid_rows)
	for cell in _target_cells:
		if not bounds.has_point(cell): continue
		var box := Rect2(cell_origin(cell), Vector2.ONE * cell_size)
		_target.draw_rect(box.grow(-2), Color(color, 0.40))
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if cell + dir in _target_cells and bounds.has_point(cell + dir): continue
			var mid := box.get_center() + Vector2(dir) * ((cell_size - stroke) * 0.5 - 2)
			var edge := Vector2(dir).orthogonal() * (cell_size * 0.5 - 2)
			_target.draw_line(mid - edge, mid + edge, Color("253040"), stroke + 3.0)
			_target.draw_line(mid - edge, mid + edge, color, stroke)


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	if not (allow_drop and data is Dictionary and data.has("grab_cell")): return false
	var local := _pointer if _pointer.is_finite() else at
	return Rect2(Vector2.ZERO, size).has_point(local) and _can_place(data, _cell_for(local, data))


func _drop_data(at: Vector2, data: Variant) -> void:
	if not _can_drop_data(at, data): return
	var local := _pointer if _pointer.is_finite() else at
	item_dropped.emit(data, container_name, _cell_for(local, data))


func _quick_transfer(entry: Dictionary) -> void:
	var target := "bag" if container_name == "locker" else "locker"
	var problem: String = state.auto_place({"source": container_name, "id": entry.id}, target)
	SoundEvents.result("item_place_ui", problem.is_empty())
	if not problem.is_empty():
		quick_transferred.emit(problem)
		return
	var destination := "储物柜" if target == "locker" else "背包"
	quick_transferred.emit("%s 已放入%s" % [state.item_name(entry.kind), destination])


class _GridItemCard extends Control:
	func _make_custom_tooltip(for_text: String) -> Object:
		return Helper.item_tooltip(for_text)

	var _carrying := false
	var _preview: Control
	var grid: Control
	var entry: Dictionary = {}

	func _ready() -> void:
		set_process_input(false)
		mouse_entered.connect(func():
			if grid != null:
				grid._on_item_hover(entry, get_rect(), true)
		)
		mouse_exited.connect(func():
			if grid != null:
				grid._on_item_hover(entry, get_rect(), false)
		)

	func _get_drag_data(at: Vector2) -> Variant:
		if grid == null or grid.state == null or not grid.allow_drop: return null
		grid._on_item_hover(entry, get_rect(), false)
		_carrying = true
		_preview = Helper.start_item_drag(self, at)
		set_process_input(true)
		SoundEvents.play("item_pickup_ui")
		return {"source": grid.container_name, "id": int(entry.id), "kind": str(entry.kind),
			"rotated": entry.rotated, "mirrored": bool(entry.get("mirrored", false)),
			"grab_cell": Vector2i((at / grid.cell_size).floor())}

	# Only the source card rotates a drag. The saved entry changes on a valid drop.
	func _input(event: InputEvent) -> void:
		if not _carrying or not event is InputEventMouseButton or not event.pressed: return
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: return
		var data: Variant = get_viewport().gui_get_drag_data()
		if not data is Dictionary or data.get("id") != entry.id: return
		get_viewport().set_input_as_handled()
		var original: Vector2i = grid.state.footprint(entry.kind)
		var grab: Vector2i = data.grab_cell
		data.rotated = not data.rotated
		# Keep the picked cell under the cursor as the preview pivots around the mouse.
		if data.rotated:
			data.grab_cell = Vector2i(original.y - 1 - grab.y, grab.x)
		else:
			data.grab_cell = Vector2i(grab.y, original.y - 1 - grab.x)
		if is_instance_valid(_preview):
			_preview.rotation = (int(data.rotated) - int(entry.rotated)) * PI * 0.5
		SoundEvents.play("item_rotate")
		get_tree().call_group("cargo_drop_targets", "_update_target")

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END and _carrying:
			set_process_input(false)
			_carrying = false
			_preview = null
			Helper.finish_item_drag(self)
			if not get_viewport().gui_is_drag_successful(): SoundEvents.play("ui_error")

	# A long item can overlap its old footprint while moving by a single cell.
	func _can_drop_data(at: Vector2, data: Variant) -> bool:
		return grid._can_drop_data(position + at - grid.get_scroll_offset(), data)

	func _drop_data(at: Vector2, data: Variant) -> void:
		grid._drop_data(position + at - grid.get_scroll_offset(), data)

	func _gui_input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or grid == null:
			return
		if event.pressed and event.shift_pressed and grid.allow_drop:
			accept_event()
			grid._quick_transfer(entry)
		elif not event.pressed:
			grid.item_clicked.emit(grid.container_name, entry)
