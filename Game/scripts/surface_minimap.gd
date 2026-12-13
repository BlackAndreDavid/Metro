extends Control

const Block = preload("res://scripts/exploration/authored_surface.gd")
const PANEL := preload("res://assets/textures/ui/exploration_minimap_panel.png")
const CURRENT_COLOR := Color("891bff")
const VISITED_COLOR := Color("8e9194")
const UNVISITED_COLOR := Color("a6a6a6")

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
	draw_texture_rect(PANEL, Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color("777777"), false)
	draw_authored_window(street.minimap_window())

func draw_authored_window(window: Dictionary) -> void:
	var gap := (size - Vector2(42, 40)) / 3.0
	for link in window.links:
		draw_line(size / 2.0 + Vector2(link[0]) * gap, size / 2.0 + Vector2(link[1]) * gap, Color("f1f1f1"), 3.0, true)
	for point in window.cells:
		var cell: Dictionary = window.cells[point]
		var at := size / 2.0 + Vector2(point) * gap
		var fill := CURRENT_COLOR if cell.current else VISITED_COLOR if cell.visited else UNVISITED_COLOR
		draw_rect(Rect2(at - Vector2(13, 11), Vector2(26, 22)), fill)
		draw_string(font, at + Vector2(-gap.x / 2.0, 24), cell.name, HORIZONTAL_ALIGNMENT_CENTER, gap.x, 11, Color("303036"))
