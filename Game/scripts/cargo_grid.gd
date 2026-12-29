extends Control

var host: Control
var container: String
var cell_size := 52
var hover_cell := Vector2i(-1, -1)
var _carried: Control
var _within_cell := Vector2.ZERO
# Canvas draw commands keep texture RIDs, not the catalogue resources that own them.
var drawn_textures: Array[Texture2D] = []

func setup(owner_ui: Control, target: String, pixels: int) -> void:
	add_to_group("item_sheet_views")
	host = owner_ui
	container = target
	cell_size = pixels
	size = Vector2(host.state.grid_size(container) * cell_size)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(_leave_grid)

func refresh_item_sheet() -> void:
	queue_redraw()

func _leave_grid() -> void:
	hover_cell = Vector2i(-1, -1)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_cell = cell_at(event.position)
		queue_redraw()
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.shift_pressed:
				var entry:Dictionary=host.state.entry_at(container,cell_at(event.position))
				if not entry.is_empty():host.select_cargo(container,entry.id);host.quick_place_selected()
				accept_event();return
			host.click_cell(container, cell_at(event.position))
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			host.clear_selection()
			accept_event()

func cell_origin(cell: Vector2i) -> Vector2:
	return Vector2(cell * cell_size)

func cell_at(at: Vector2) -> Vector2i:
	return Vector2i((at / cell_size).floor())

func _get_tooltip(at: Vector2) -> String:
	var entry: Dictionary = host.state.entry_at(container, cell_at(at))
	if entry.is_empty():
		return ""
	var extra := " · %d%%" % entry.charge if entry.kind == "aaa" else ""
	return "%s%s\n%s" % [_tooltip_title(entry), extra, host.state.ITEM_DEFINITIONS[entry.kind].description]

func _tooltip_title(entry: Dictionary) -> String:
	var shape: Vector2i = host.state.footprint(entry.kind, entry.rotated)
	return "%s · %s · %d × %d" % [host.state.item_name(entry.kind), host.state.rarity_name(entry.kind), shape.x, shape.y]

func _get_drag_data(at: Vector2) -> Variant:
	var entry: Dictionary = host.state.entry_at(container, cell_at(at))
	if entry.is_empty():
		return null
	host.select_cargo(container, entry.id)
	if host.selection.get("id") != entry.id: return null
	var grabbed:=cell_at(at)-Vector2i(entry.x,entry.y)
	var dimensions: Vector2i=host.state.ITEM_DEFINITIONS[entry.kind].inventory_size
	if entry.rotated:grabbed=Vector2i(grabbed.y,dimensions.y-1-grabbed.x)
	if entry.get("mirrored",false):grabbed.x=dimensions.x-1-grabbed.x
	host.selection.grab_local=grabbed
	if host.state.ITEM_DEFINITIONS[entry.kind].texture == null:
		set_drag_preview(host.drag_preview())
	else:
		var relative := at - (cell_origin(cell_at(at)) + Vector2.ONE * (cell_size * 0.5))
		_within_cell = _orientation(entry).affine_inverse() * relative
		_carried = Control.new()
		_carried.name = "CarriedItem"
		_carried.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_carried.draw.connect(_draw_carried)
		set_drag_preview(_carried)
	return host.selection

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_carried = null
		_leave_grid()

func _orientation(item: Dictionary) -> Transform2D:
	return Transform2D(PI/2 if item.rotated else 0.0, Vector2(-1, 1) if item.get("mirrored", false) else Vector2.ONE, 0, Vector2.ZERO)

func _grabbed_cell() -> Vector2i:
	var grabbed: Vector2i=host.selection.get("grab_local",Vector2i.ZERO)
	if host.selection.has("grab_local"):
		var entry: Dictionary=host.state.picked(host.selection.source,host.selection.id)
		if not entry.is_empty():
			var dimensions: Vector2i=host.state.ITEM_DEFINITIONS[entry.kind].inventory_size
			if host.selection.get("mirrored",false):grabbed.x=dimensions.x-1-grabbed.x
			if host.selection.rotated:grabbed=Vector2i(dimensions.y-1-grabbed.y,grabbed.x)
	return grabbed

func _pointer_in_grid() -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * Vector2(host.pointer_position)

func drag_cell() -> Vector2i:
	var grabbed := _grabbed_cell()
	if container == "pocket":
		grabbed.y = 0
		if host.state.picked(host.selection.source,host.selection.id).get("kind") == "wrench": grabbed.x = 0
	return cell_at(_pointer_in_grid()) - grabbed

func _draw_carried() -> void:
	if not is_instance_valid(_carried) or host.selection.is_empty(): return
	var selected: Dictionary = host.state.picked(container, host.selection.id)
	if selected.is_empty(): return
	var cursor := (Vector2(_grabbed_cell()) + Vector2.ONE * 0.5) * cell_size + _orientation(host.selection) * _within_cell
	var dimensions: Vector2i = host.state.footprint(selected.kind, host.selection.rotated)
	_draw_icon(_carried, selected.kind, host.selection, Rect2(-cursor, dimensions * cell_size))

# Both draw paths use the source grid's pixels, including custom texture bindings.
func _draw_icon(canvas: Control, kind: String, orientation: Dictionary, frame: Rect2) -> void:
	var definition: Resource = host.state.ITEM_DEFINITIONS[kind]
	var texture: Texture2D = definition.texture
	if texture == null: return
	drawn_textures.append(texture)
	var binding: Dictionary = definition.texture_binding
	var turn: bool = host.state.Equipment.icon_rotated(container, kind, orientation.rotated)
	var transform := _orientation({"rotated":turn, "mirrored":orientation.get("mirrored",false)})
	transform.origin = frame.get_center()
	var pixels: Vector2
	if not binding.is_empty():
		var center := Vector2(float(binding.x) + float(binding.width) / 2, float(binding.y) + float(binding.height) / 2)
		var offset := (center - Vector2(definition.inventory_size) / 2) * cell_size
		transform *= Transform2D(deg_to_rad(float(binding.get("rotation", 0))), offset)
		pixels = Vector2(binding.width, binding.height) * cell_size
	else:
		var area := (frame.grow(-3).size - Vector2(12, 24)).max(Vector2(8, 8))
		var raw := texture.get_size()
		var oriented := Vector2(raw.y, raw.x) if turn else raw
		pixels = raw * minf(area.x / oriented.x, area.y / oriented.y)
		transform.origin.y -= 6
	canvas.draw_set_transform_matrix(transform)
	canvas.draw_texture_rect(texture, Rect2(-pixels / 2, pixels), false, Color("878787") if kind == "old_suit_cell" else Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO)

func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
	hover_cell = drag_cell()
	queue_redraw()
	return payload is Dictionary and payload == host.selection and host.state.can_place(host.selection,container,hover_cell)

func _drop_data(_at: Vector2, _payload: Variant) -> void:
	host.move_cargo(container, drag_cell())

func _draw() -> void:
	drawn_textures.clear()
	if host == null:
		return
	var bounds: Vector2i = host.state.grid_size(container)
	draw_rect(Rect2(Vector2.ZERO, size), Color("303033"))
	for y in range(bounds.y):
		for x in range(bounds.x):
			var origin := Vector2(x * cell_size, y * cell_size)
			var square := Rect2(origin + Vector2.ONE, Vector2.ONE * (cell_size - 2))
			draw_rect(square, Color("535159"))
			draw_rect(square, Color("aaa5ad"), false)
			draw_rect(Rect2(origin + Vector2(5, 5), Vector2(2, 2)), Color("55555a"))
	for entry in host.state.entries(container):
		var box: Rect2i = host.state.item_rect(entry)
		var rect := Rect2(box.position * cell_size, box.size * cell_size).grow(-3)
		var tint: Color = host.state.rarity_color(entry.kind)
		var active: bool = host.selection.get("source") == container and host.selection.get("id") == entry.id
		var cells: Array = host.state.item_cells(entry)
		for cell: Vector2i in cells:
			var occupied := Rect2(cell * cell_size, Vector2.ONE * cell_size)
			draw_rect(occupied, Color(tint, 0.3))
			for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if cell + dir in cells: continue
				var middle := occupied.get_center() + Vector2(dir) * (cell_size * 0.5 - 1.5)
				var edge := Vector2(dir).orthogonal() * cell_size * 0.5
				draw_line(middle - edge, middle + edge, Color.WHITE if active else tint, 2.0)
		if active and is_instance_valid(_carried):
			_carried.queue_redraw()
			continue
		var title: String = host.state.item_name(entry.kind)
		# The tooltip retains the full name.
		var title_size := 12
		while title_size > 8 and host.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > rect.size.x - 6:
			title_size -= 1
		draw_string(host.font, rect.position + Vector2(3, rect.size.y-5), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x-6, title_size, Color("f0ebdf"))
		if host.state.ITEM_DEFINITIONS.has(entry.kind):
			var pose: Dictionary = {"rotated": entry.rotated, "mirrored": host.selection.get("mirrored", false)} if active else entry
			_draw_icon(self, entry.kind, pose, Rect2(box.position * cell_size, box.size * cell_size))

		if entry.kind == "aaa":
			draw_string(host.font, rect.position+Vector2(rect.size.x-30,13), "%d%%" % entry.charge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tint)
		elif box.size.y >= 2:
			draw_string(host.font, rect.position+Vector2(rect.size.x-27,13), "%d×%d" % [box.size.x, box.size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
	_draw_placement(bounds)

func _draw_placement(bounds: Vector2i) -> void:
	if host.selection.is_empty(): return
	if get_viewport().gui_is_dragging():
		var local := _pointer_in_grid()
		if not Rect2(Vector2.ZERO, size).has_point(local): return
		hover_cell = drag_cell()
	elif not Rect2i(Vector2i.ZERO, bounds).has_point(hover_cell):
		return
	var selected: Dictionary = host.state.picked(host.selection.source, host.selection.id)
	if selected.is_empty():
		return
	var valid: bool = host.state.can_place(host.selection,container,hover_cell)
	var color := Color("91ddc0") if valid else Color("ff9a8d")
	var candidate: Dictionary = host.state.drop_pose(host.selection, container, hover_cell)
	for cell in host.state.item_cells(candidate):
		if Rect2i(Vector2i.ZERO,bounds).has_point(cell):
			var ghost := Rect2(cell_origin(cell),Vector2.ONE*cell_size).grow(-2)
			draw_rect(ghost,Color(color,0.28));draw_rect(ghost,color,false,2)
