extends Control

const Block = preload("res://scripts/exploration/authored_surface.gd")
const CURRENT_COLOR := Color("f0cc91")
const VISITED_COLOR := Color("b9b3cb")
const UNVISITED_COLOR := Color("51495f")

var street: Block
var font: Font

func setup(block: Block, ui_font: Font) -> void:
	street = block
	font = ui_font
	mouse_filter = MOUSE_FILTER_IGNORE
	street.moved.connect(update_location)
	update_location()

func update_location() -> void:
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(street):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("211f31ed"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("72617a"), false)
	draw_authored_window(street.minimap_window())

func draw_authored_window(window: Dictionary) -> void:
	var gap := (size - Vector2(42, 40)) / 3.0
	for link in window.links:
		draw_line(size / 2.0 + Vector2(link[0]) * gap, size / 2.0 + Vector2(link[1]) * gap, Color("897991"), 3.0, true)
	for point in window.cells:
		var cell: Dictionary = window.cells[point]
		var at := size / 2.0 + Vector2(point) * gap
		var fill := CURRENT_COLOR if cell.current else VISITED_COLOR if cell.visited else UNVISITED_COLOR
		draw_rect(Rect2(at - Vector2(13, 11), Vector2(26, 22)), fill)
		draw_string(font, at + Vector2(-gap.x / 2.0, 24), cell.name, HORIZONTAL_ALIGNMENT_CENTER, gap.x, 11, Color("f2eadd"))
