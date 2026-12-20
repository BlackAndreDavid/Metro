extends RefCounted
## Reusable juicy hover/press lift & highlight component for Godot 4 UI buttons.
## Automatically sets center pivots, kills overlapping tweens, and animates visual sibling groups together.


static func bind(hit_btn: BaseButton, visual_targets: Array = [], lift_px: float = 5.0, hover_scale: float = 1.055, brightness: float = 1.13) -> void:
	if hit_btn == null or not is_instance_valid(hit_btn):
		return
	var targets: Array = []
	for t in visual_targets:
		if t is Control and is_instance_valid(t):
			var c := t as Control
			c.pivot_offset = c.size * 0.5
			c.set_meta("_jfx_base_pos", c.position)
			c.set_meta("_jfx_base_scale", c.scale)
			c.set_meta("_jfx_base_mod", c.modulate)
			targets.append(c)
	if targets.is_empty():
		hit_btn.pivot_offset = hit_btn.size * 0.5
		hit_btn.set_meta("_jfx_base_pos", hit_btn.position)
		hit_btn.set_meta("_jfx_base_scale", hit_btn.scale)
		hit_btn.set_meta("_jfx_base_mod", hit_btn.modulate)
		targets.append(hit_btn)

	hit_btn.mouse_entered.connect(func():
		_animate_targets(hit_btn, targets, -lift_px, hover_scale, brightness, 0.14, Tween.TRANS_BACK, Tween.EASE_OUT)
	)
	hit_btn.mouse_exited.connect(func():
		_animate_targets(hit_btn, targets, 0.0, 1.0, 1.0, 0.16, Tween.TRANS_SINE, Tween.EASE_OUT)
	)
	hit_btn.button_down.connect(func():
		_animate_targets(hit_btn, targets, 1.0, 0.96, 1.05, 0.07, Tween.TRANS_QUINT, Tween.EASE_OUT)
	)
	hit_btn.button_up.connect(func():
		var hovered := hit_btn.is_hovered()
		_animate_targets(
			hit_btn,
			targets,
			-lift_px if hovered else 0.0,
			hover_scale if hovered else 1.0,
			brightness if hovered else 1.0,
			0.11,
			Tween.TRANS_BACK,
			Tween.EASE_OUT
		)
	)


static func _animate_targets(owner: Control, targets: Array, dy: float, scale_mul: float, bright: float, duration: float, trans: Tween.TransitionType, ease_t: Tween.EaseType) -> void:
	if not is_instance_valid(owner):
		return
	if owner.has_meta("_jfx_tw"):
		var prev: Tween = owner.get_meta("_jfx_tw")
		if prev != null and prev.is_valid():
			prev.kill()
	if DisplayServer.get_name() == "headless":
		return
	var tw := owner.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	for t in targets:
		if not is_instance_valid(t):
			continue
		var c := t as Control
		c.pivot_offset = c.size * 0.5
		var base_pos: Vector2 = c.get_meta("_jfx_base_pos", c.position)
		var base_sc: Vector2 = c.get_meta("_jfx_base_scale", Vector2.ONE)
		var base_mod: Color = c.get_meta("_jfx_base_mod", Color.WHITE)
		var col := Color(
			minf(1.35, base_mod.r * bright),
			minf(1.35, base_mod.g * bright),
			minf(1.35, base_mod.b * bright),
			base_mod.a
		)
		tw.tween_property(c, "position", base_pos + Vector2(0.0, dy), duration).set_trans(trans).set_ease(ease_t)
		tw.tween_property(c, "scale", base_sc * scale_mul, duration).set_trans(trans).set_ease(ease_t)
		tw.tween_property(c, "modulate", col, duration * 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	owner.set_meta("_jfx_tw", tw)
