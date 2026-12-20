extends RefCounted
## Unified UI motion helpers (Arknights / Citizen Sleeper inspired snappy eases).
## Zero-blocking in headless mode so automated tests keep synchronous semantics.


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func pop_in(node: Control, offset_y: float = 28.0, start_scale: float = 0.96, duration: float = 0.22) -> void:
	if node == null or not is_instance_valid(node) or is_headless():
		return
	var base_pos: Vector2 = node.get_meta("_motion_base_pos") if node.has_meta("_motion_base_pos") else node.position
	node.set_meta("_motion_base_pos", base_pos)
	if node.has_meta("_motion_tw"):
		var old_tw: Tween = node.get_meta("_motion_tw")
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()

	node.pivot_offset = node.size * 0.5
	node.position = base_pos + Vector2(0.0, offset_y)
	node.scale = Vector2.ONE * start_scale
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(node, "position", base_pos, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration * 0.78).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	node.set_meta("_motion_tw", tw)


static func pop_out_hide(node: Control, offset_y: float = 20.0, end_scale: float = 0.96, duration: float = 0.14) -> void:
	if node == null or not is_instance_valid(node):
		return
	if is_headless():
		node.visible = false
		return
	var base_pos: Vector2 = node.get_meta("_motion_base_pos") if node.has_meta("_motion_base_pos") else node.position
	node.set_meta("_motion_base_pos", base_pos)
	if node.has_meta("_motion_tw"):
		var old_tw: Tween = node.get_meta("_motion_tw")
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()

	node.pivot_offset = node.size * 0.5
	var tw := node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(node, "position", base_pos + Vector2(0.0, offset_y), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "scale", Vector2.ONE * end_scale, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		if is_instance_valid(node):
			node.visible = false
			node.position = base_pos
			node.scale = Vector2.ONE
			node.modulate.a = 1.0
	)
	node.set_meta("_motion_tw", tw)


static func slide_in(node: Control, from_offset: Vector2, duration: float = 0.22) -> void:
	if node == null or not is_instance_valid(node) or is_headless():
		return
	var base_pos: Vector2 = node.get_meta("_motion_base_pos") if node.has_meta("_motion_base_pos") else node.position
	node.set_meta("_motion_base_pos", base_pos)
	if node.has_meta("_motion_tw"):
		var old_tw: Tween = node.get_meta("_motion_tw")
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()

	node.position = base_pos + from_offset
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(node, "position", base_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration * 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	node.set_meta("_motion_tw", tw)


static func stagger_children(parent: Node, delay_step: float = 0.028, offset_y: float = 18.0, duration: float = 0.18) -> void:
	if parent == null or is_headless():
		return
	var idx := 0
	for ch in parent.get_children():
		if not (ch is Control) or not (ch as Control).visible:
			continue
		var c := ch as Control
		var base_pos: Vector2 = c.get_meta("_motion_base_pos") if c.has_meta("_motion_base_pos") else c.position
		c.set_meta("_motion_base_pos", base_pos)
		c.position = base_pos + Vector2(0.0, offset_y)
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(float(idx) * delay_step)
		tw.set_parallel(true)
		tw.tween_property(c, "position", base_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		idx += 1
