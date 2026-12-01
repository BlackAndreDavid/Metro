@tool
extends RefCounted

const Prop = preload("res://scripts/exploration/street_prop.gd")
const Street = preload("res://scripts/exploration/street_scene.gd")
const COLORS := {"art": Color.GOLD, "left": Color.SALMON, "right": Color.SALMON,
	"reach": Color.CORNFLOWER_BLUE, "door": Color.SKY_BLUE, "landing": Color.PALE_GREEN}
var plugin: EditorPlugin
var target: Prop
var drag_target: Prop
var drag_key := ""
var origin := Vector2.ZERO
var before := {}
var enabled := false

func select(node: Prop) -> void:
	cancel()
	target = node
	plugin.update_overlays()

func axis(node: Prop) -> Transform2D:
	var parent := node.get_parent()
	while parent != null and not parent is Street:
		parent = parent.get_parent()
	if parent is Street:
		var basis: Transform2D = parent.get_global_transform_with_canvas()
		basis.origin = node.get_global_transform_with_canvas().origin
		return basis
	var canvas := node.get_canvas_transform()
	canvas.origin = node.get_global_transform_with_canvas().origin
	return canvas

func handles(node: Prop) -> Dictionary:
	var result := {"art": node.get_global_transform_with_canvas() * node.offset}
	var map := axis(node)
	if node.kind in [1, 3, 4]:
		var width := node.edit_collision_width()
		result.left = map * Vector2(node.collision_offset - width / 2, -12)
		result.right = map * Vector2(node.collision_offset + width / 2, -12)
	if node.kind in [2, 3, 4]:
		var door := node.door_offset if node.kind == 3 else 0.0
		result.reach = map * Vector2(door + node.reach, -47)
		if node.kind == 3:
			result.door = map * Vector2(door, -31)
		if node.kind in [2, 3]:
			result.landing = map * Vector2(node.landing_offset, 7)
	return result

func draw(view: Control) -> void:
	if not enabled or not is_instance_valid(target) or not target.is_inside_tree() or target.preserve_legacy_style:
		return
	var points := handles(target)
	for key in points:
		var at: Vector2 = points[key]
		view.draw_circle(at, 7, Color(0.06, 0.07, 0.1))
		view.draw_circle(at, 5, COLORS[key])

func input(event: InputEvent) -> bool:
	if not enabled or not is_instance_valid(target) or target.preserve_legacy_style:
		return false
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not drag_key.is_empty():
		cancel()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed and not drag_key.is_empty():
			finish()
			return true
		if event.pressed:
			var points := handles(target)
			for key in points:
				if event.position.distance_to(points[key]) <= 9:
					drag_target = target
					drag_key = key
					origin = event.position
					before = snapshot(target, key)
					return true
	if event is InputEventMouseMotion and is_instance_valid(drag_target):
		var matrix := drag_target.get_global_transform_with_canvas() if drag_key == "art" else axis(drag_target)
		if not is_zero_approx(matrix.determinant()):
			var delta: Vector2 = matrix.affine_inverse() * event.position - matrix.affine_inverse() * origin
			update_drag(delta, event.shift_pressed)
		return true
	return false

func snapshot(node: Prop, key: String) -> Dictionary:
	match key:
		"art": return {"offset": node.offset}
		"left", "right": return {"collision_offset": node.collision_offset, "collision_width": node.collision_width}
		"reach": return {"reach": node.reach}
		"door": return {"door_offset": node.door_offset}
		"landing": return {"landing_offset": node.landing_offset}
	return {}

func update_drag(delta: Vector2, snap: bool) -> void:
	var step := 8.0 if snap else 1.0
	delta = delta.snapped(Vector2.ONE * step)
	match drag_key:
		"art": drag_target.offset = before.offset + delta
		"left", "right":
			var width: float = before.collision_width
			if width <= 0:
				width = drag_target.default_collision_width()
			var left: float = before.collision_offset - width / 2
			var right: float = before.collision_offset + width / 2
			if drag_key == "left":
				left = clampf(left + delta.x, right - 1000, right - 1)
			else:
				right = clampf(right + delta.x, left + 1, left + 1000)
			drag_target.collision_width = right - left
			drag_target.collision_offset = (left + right) / 2
		"reach": drag_target.reach = clampf(before.reach + delta.x, 4, 400)
		"door": drag_target.door_offset = before.door_offset + delta.x
		"landing": drag_target.landing_offset = before.landing_offset + delta.x
	plugin.update_overlays()

func commit(node: Prop, action: String, old: Dictionary, changed: Dictionary) -> void:
	if old == changed:
		return
	var history := plugin.get_undo_redo()
	history.create_action(action, UndoRedo.MERGE_DISABLE, node)
	for key in changed:
		history.add_do_property(node, key, changed[key])
		history.add_undo_property(node, key, old[key])
	history.add_do_method(plugin, "update_overlays")
	history.add_undo_method(plugin, "update_overlays")
	history.commit_action()

func finish() -> void:
	if is_instance_valid(drag_target):
		commit(drag_target, "微调 Metro 场景对象", before, snapshot(drag_target, drag_key))
	drag_target = null
	drag_key = ""
	before = {}

func cancel() -> void:
	if is_instance_valid(drag_target):
		for key in before:
			drag_target.set(key, before[key])
	drag_target = null
	drag_key = ""
	before = {}
