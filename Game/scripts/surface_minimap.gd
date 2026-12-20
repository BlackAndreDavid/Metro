extends Control

var street: Control

func setup(block: Control) -> void:
	street = block
	mouse_filter = MOUSE_FILTER_IGNORE
	street.moved.connect(update_location)

func update_location() -> void:
	queue_redraw()

func _draw() -> void:
	if is_instance_valid(street):
		draw_authored_window(street.minimap_window())

func draw_authored_window(window: Dictionary) -> void:
	var gap := (size - Vector2(40, 44)) / 2.6
	for link in window.links:
		draw_line(size / 2.0 + Vector2(link[0]) * gap, size / 2.0 + Vector2(link[1]) * gap, Color("f1f1f1"), 3.0, true)
	for point in window.cells:
		var cell: Dictionary = window.cells[point]
		var at := size / 2.0 + Vector2(point) * gap
		var fill := Color("69789e") if cell.current else Color("989a9e")
		draw_rect(Rect2(at - Vector2(15, 15), Vector2(30, 30)), fill)
