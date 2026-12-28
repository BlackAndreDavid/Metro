extends Control

var street: Control

func setup(block: Control) -> void:
	street = block
	mouse_filter = MOUSE_FILTER_IGNORE
	street.map_cell_entered.connect(update_location.unbind(1))
	queue_redraw()

func update_location() -> void:
	queue_redraw()

func _draw() -> void:
	if is_instance_valid(street):
		draw_authored_window(street.minimap_window())

func draw_authored_window(window: Dictionary) -> void:
	if window.cells.is_empty(): return
	# The surface API uses player-relative keys. Fit their full extent so the map
	# stays fixed when the player crosses a street and only the marker moves.
	var low := Vector2.ZERO
	var high := Vector2.ZERO
	for point in window.cells:
		low = low.min(Vector2(point))
		high = high.max(Vector2(point))
	var extent := high - low + Vector2.ONE
	var step := minf(size.x / extent.x, size.y / extent.y) * 0.96
	var origin := size * 0.5 - (low + high) * step * 0.5
	var side := minf(step * 0.50, minf(size.x, size.y) * 0.18)
	var width := maxf(1.0, side * 0.15)
	for link in window.links:
		draw_line(origin + Vector2(link[0]) * step, origin + Vector2(link[1]) * step, Color("787e92"), width, true)
	for point in window.cells:
		var cell: Dictionary = window.cells[point]
		var at := (origin + Vector2(point) * step).round()
		var box := Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side)
		if cell.current:
			draw_rect(box.grow(width), Color("343049"))
			draw_rect(box, Color("e18a5c"))
			draw_circle(at, side * 0.20, Color("fff4dc"), true, -1.0, true)
		else:
			draw_rect(box, Color("69789e") if cell.visited else Color("b3bbcc"))
			draw_rect(box, Color("656b80"), false, maxf(1.0, width * 0.5))
			if not cell.station:
				draw_rect(box.grow(-side * 0.19), Color("e2e2e4"))
