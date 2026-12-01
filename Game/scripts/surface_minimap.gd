extends Control

const Block = preload("res://scripts/surface_block.gd")
const CELL_SIZE := Vector2(28, 28)
const SPACING := Vector2(76, 48)
const CURRENT_COLOR := Color("f0cc91")
const VISITED_COLOR := Color("b9b3cb")
const UNVISITED_COLOR := Color("51495f")

var street: Block
var font: Font
var current := Vector2i(-1, -1)
var links: Array[Array] = []

func setup(block: Block, ui_font: Font) -> void:
	street = block
	font = ui_font
	links = street.map_connections()
	mouse_filter = MOUSE_FILTER_IGNORE
	street.moved.connect(update_location)
	update_location()

func update_location() -> void:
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("211f31ed"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("72617a"), false)
	if street.street_scenes.has(street.row):
		draw_street_grid()
		return
	for link in links:
		draw_line(center(link[0]), center(link[1]), Color("897991"), 5.0)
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
		var ink := Color("f2eadd") if point == current else VISITED_COLOR
		draw_string(font, Vector2(at.x - 38, label_y), portal.station_name, HORIZONTAL_ALIGNMENT_CENTER, 76, 13, ink)

func draw_street_grid() -> void:
	var focus := street.garage_row if street.garage_row >= 0 else street.row
	var visible_rows := street_window(street.street_scenes, focus)
	for index in visible_rows:
		visible_rows[index] = size / 2 + Vector2(visible_rows[index]) * Vector2(72, 44)
	for passage in street.scene_exits:
		if visible_rows.has(passage.row) and visible_rows.has(passage.to_row):
			draw_line(visible_rows[passage.row], visible_rows[passage.to_row], VISITED_COLOR, 3)
	for junction in street.JUNCTIONS:
		var other: int = junction.row + 1
		if visible_rows.has(junction.row) and visible_rows.has(other):
			draw_line(visible_rows[junction.row], visible_rows[other], VISITED_COLOR, 3)
	for index in visible_rows:
		var at: Vector2 = visible_rows[index]
		draw_rect(Rect2(at-Vector2(32, 14), Vector2(64, 28)), CURRENT_COLOR if index == focus else UNVISITED_COLOR)
		draw_string(font, at-Vector2(30, -4), street.street_scenes[index].name, HORIZONTAL_ALIGNMENT_CENTER, 60, 12,
			Color("292738") if index == focus else Color.WHITE)

static func street_window(streets: Dictionary, focus: int) -> Dictionary:
	var origin: Vector2i = streets.get(focus, {}).get("grid", Vector2i.ZERO)
	var result := {}
	var occupied := {}
	for index in streets:
		var spec: Dictionary = streets[index]
		var delta: Vector2i = spec.grid - origin
		if not spec.underground and absi(delta.x) <= 1 and absi(delta.y) <= 1 and not occupied.has(delta):
			result[index] = delta
			occupied[delta] = true
	return result
