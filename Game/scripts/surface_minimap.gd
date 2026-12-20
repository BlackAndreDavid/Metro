extends Control

const Block = preload("res://scripts/surface_block.gd")
const CELL_SIZE := Vector2(28, 28)
const SPACING := Vector2(76, 48)
const PANEL := preload("res://assets/textures/ui/exploration_minimap_panel.png")
const CURRENT_COLOR := Color("891bff")
const VISITED_COLOR := Color("8e9194")
const UNVISITED_COLOR := Color("a6a6a6")

var street: Block
var font: Font
var current := Vector2i(-1, -1)
var links: Array[Array] = []
var use_psd_panel := false

func setup(block: Block, ui_font: Font) -> void:
	street = block
	font = ui_font
	if not street.has_method("minimap_window"):
		links = street.map_connections()
	mouse_filter = MOUSE_FILTER_IGNORE
	street.moved.connect(update_location)
	update_location()

func update_location() -> void:
	if street.has_method("minimap_window"):
		queue_redraw()
		return
	var point := street.cell()
	if point != current:
		current = point
	queue_redraw()

func columns() -> int:
	return maxi(1,ceili(street.WIDTH/street.SEGMENT))

func spacing() -> Vector2:
	return Vector2(minf(SPACING.x,(size.x-64)/maxi(1,columns()-1)),minf(SPACING.y,(size.y-60)/maxi(1,street.CELL_NAMES.size()-1)))

func center(point: Vector2i) -> Vector2:
	var span := Vector2(columns() - 1, street.CELL_NAMES.size() - 1) * spacing()
	return (size - span) * 0.5 + Vector2(float(point.x)+street.street_start(point.y)/street.SEGMENT,float(point.y)) * spacing()

func _draw() -> void:
	if street == null:
		return
	if not use_psd_panel:
		draw_texture_rect(PANEL, Rect2(Vector2.ZERO, size), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color("777777"), false)
	if street.has_method("minimap_window"):
		draw_authored_window(street.call("minimap_window"))
		return
	for link in links:
		draw_line(center(link[0]), center(link[1]), Color("f1f1f1"), 5.0)
	for row in range(street.CELL_NAMES.size()):
		for column in range(street.CELL_NAMES[row].size()):
			var point := Vector2i(column, row)
			var fill := UNVISITED_COLOR
			if point == current:
				fill = CURRENT_COLOR
			elif street.visited.has(point):
				fill = VISITED_COLOR
			var cell_size := Vector2(minf(CELL_SIZE.x,spacing().x*0.65),minf(CELL_SIZE.y,spacing().y*0.65))
			var bounds := Rect2(center(point) - cell_size * 0.5, cell_size)
			draw_rect(bounds, fill)
			draw_rect(bounds, fill.lightened(0.28), false)
	var portal = street.station_nodes.get(street.state.station)
	if portal != null:
		var point := Vector2i(street.street_column(portal.position.x, int(portal.position.y)), int(portal.position.y))
		var at := center(point)
		var label_y := at.y + 28.0 if point.y == Block.SOUTH else at.y - 18.0
		var ink := Color("31343b")
		draw_string(font, Vector2(at.x - 38, label_y), portal.station_name, HORIZONTAL_ALIGNMENT_CENTER, 76, 13, ink)

func draw_authored_window(window: Dictionary) -> void:
	var gap := (size - Vector2(40, 44)) / 2.6
	for link in window.links:
		draw_line(size / 2.0 + Vector2(link[0]) * gap, size / 2.0 + Vector2(link[1]) * gap, Color("f1f1f1"), 3.0, true)
	for point in window.cells:
		var cell: Dictionary = window.cells[point]
		var at := size / 2.0 + Vector2(point) * gap
		var fill := Color("69789e") if cell.current else Color("989a9e") if cell.visited else Color("989a9e")
		draw_rect(Rect2(at - Vector2(15, 15), Vector2(30, 30)), fill)
		draw_string(font, at + Vector2(-gap.x / 2.0, 25), cell.name, HORIZONTAL_ALIGNMENT_CENTER, gap.x, 8, Color("080e15"))
