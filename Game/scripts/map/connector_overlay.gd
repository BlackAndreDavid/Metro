extends Control
## Draws the glowing yellow bent connector line from the selected station to the InfoBoard header.

var source_pos := Vector2(-1, -1)
var target_pos := Vector2(900.33, 66.67)
var active_line := false


func update_endpoints(from_pos: Vector2, to_pos: Vector2, show_line: bool) -> void:
	source_pos = from_pos
	target_pos = to_pos
	active_line = show_line and from_pos.x >= 0.0
	queue_redraw()


func _draw() -> void:
	if not active_line:
		return
	var p0 := source_pos
	var p3 := target_pos
	var pts := PackedVector2Array()
	pts.append(p0)

	var dx := p3.x - p0.x
	var dy := p3.y - p0.y
	if dx > 24.0:
		var stem := minf(36.0, dx * 0.25)
		var p1 := p0 + Vector2(stem, 0.0)
		var avail_x := dx - stem - 18.0
		var diag_x := minf(absf(dy), maxf(12.0, avail_x))
		var p2 := p1 + Vector2(diag_x, dy)
		pts.append(p1)
		pts.append(p2)
	elif absf(dy) > 4.0:
		pts.append(Vector2(p0.x, p3.y))
	pts.append(p3)

	# Outer soft glow + bright yellow border + warm amber inner line
	draw_polyline(pts, Color(1.0, 0.86, 0.14, 0.18), 11.0, true)
	draw_polyline(pts, Color(1.0, 0.90, 0.20, 0.42), 7.0, true)
	draw_polyline(pts, Color(0.98, 0.88, 0.16, 0.96), 4.0, true)
	draw_polyline(pts, Color(0.80, 0.58, 0.12, 0.92), 2.0, true)

	draw_circle(p0, 3.5, Color(1.0, 0.92, 0.35, 0.95))
	draw_circle(p3, 4.5, Color(1.0, 0.90, 0.20, 0.38))
	draw_circle(p3, 3.0, Color(0.98, 0.88, 0.16, 1.0))
