extends CanvasLayer

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## Global fade-out / fade-in + terminal loading transition layer.
## Ensures heavy screens (computer desktop / full metro map) show a sleek animated loading curtain
## until assets & first GPU frames finish, then smoothly fade in. Zero-blocking in headless mode.

var _rect: ColorRect
var _snap: TextureRect
var _loader_box: Control
var _loader_lbl: Label
var _loader_bar_fill: ColorRect
var _tween: Tween
var _bar_tween: Tween
var _gen := 0


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_snap = TextureRect.new()
	_snap.name = "CrossfadeSnap"
	_snap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_snap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_snap.stretch_mode = TextureRect.STRETCH_SCALE
	_snap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_snap.visible = false
	add_child(_snap)

	_rect = ColorRect.new()
	_rect.name = "FadeRect"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.color = Color(0.03, 0.03, 0.05, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

	_build_loader_ui()


func _build_loader_ui() -> void:
	_loader_box = Control.new()
	_loader_box.name = "LoadingOverlay"
	_loader_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loader_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loader_box.visible = false
	_loader_box.modulate.a = 0.0
	add_child(_loader_box)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.04, 0.06, 0.96)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loader_box.add_child(bg)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -210.0
	center.offset_right = 210.0
	center.offset_top = -36.0
	center.offset_bottom = 36.0
	center.add_theme_constant_override("separation", 14)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loader_box.add_child(center)

	_loader_lbl = Label.new()
	_loader_lbl.text = "正在接入终端……"
	_loader_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fpath := "res://assets/fonts/NotoSansSC-Medium.ttf"
	if ResourceLoader.exists(fpath):
		var fv := FontVariation.new()
		fv.base_font = load(fpath) as Font
		fv.spacing_glyph = 2
		_loader_lbl.add_theme_font_override("font", fv)
	_loader_lbl.add_theme_font_size_override("font_size", 20)
	_loader_lbl.add_theme_color_override("font_color", Color("f7931e"))
	center.add_child(_loader_lbl)

	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(420, 6)
	track.color = Color(0.20, 0.20, 0.26, 1.0)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(track)

	_loader_bar_fill = ColorRect.new()
	_loader_bar_fill.position = Vector2.ZERO
	_loader_bar_fill.size = Vector2(110, 6)
	_loader_bar_fill.color = Color("f7931e")
	_loader_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_loader_bar_fill)


func _start_bar_anim() -> void:
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	_loader_bar_fill.position.x = 0.0
	_bar_tween = create_tween().set_loops()
	_bar_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bar_tween.tween_property(_loader_bar_fill, "position:x", 310.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bar_tween.tween_property(_loader_bar_fill, "position:x", 0.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_bar_anim() -> void:
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	_bar_tween = null


func _cancel() -> void:
	_gen += 1
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_stop_bar_anim()
	if _loader_box != null:
		_loader_box.visible = false
		_loader_box.modulate.a = 0.0


func fade_to_scene(path: String, duration: float = 0.22) -> void:
	SoundEvents.play("scene_transition")
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(path)
		return
	_cancel()
	var my_gen := _gen
	_snap.visible = false
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_rect, "color:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _tween.finished
	if my_gen != _gen:
		return
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	if my_gen != _gen:
		return
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_rect, "color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _tween.finished
	if my_gen == _gen:
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func open_with_loading(caption: String, build_action: Callable, min_hold: float = 0.28, fade_out_dur: float = 0.22) -> void:
	SoundEvents.play("terminal_boot")
	## Plays a sleek animated loading curtain while heavy resources (computer desktop / full metro map)
	## finish loading & warming up their first 2 GPU frames, then fades out smoothly.
	if DisplayServer.get_name() == "headless":
		if build_action.is_valid():
			build_action.call()
		return
	_cancel()
	var my_gen := _gen
	_snap.visible = false
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_loader_lbl.text = caption
	_loader_box.visible = true
	_loader_box.modulate.a = 0.0
	_start_bar_anim()

	# Fade loading curtain in
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_loader_box, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _tween.finished
	if my_gen != _gen:
		return

	# Let one visible frame render the loading curtain before invoking heavy work
	await get_tree().process_frame
	if my_gen != _gen:
		return
	var start_ms := Time.get_ticks_msec()
	if build_action.is_valid():
		build_action.call()

	# Wait 2 frames so SubViewport & textures upload to GPU behind the curtain
	await get_tree().process_frame
	await get_tree().process_frame
	if my_gen != _gen:
		return
	var elapsed := float(Time.get_ticks_msec() - start_ms) / 1000.0
	if elapsed < min_hold:
		await get_tree().create_timer(min_hold - elapsed, true).timeout
	if my_gen != _gen:
		return

	# Smooth fade out to reveal the completely loaded map/desktop
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_loader_box, "modulate:a", 0.0, fade_out_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _tween.finished
	if my_gen == _gen:
		_stop_bar_anim()
		_loader_box.visible = false
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func capture_crossfade(duration: float = 0.22) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _loader_box != null and _loader_box.visible:
		return
	var vp := get_viewport()
	if vp == null or vp.get_texture() == null:
		return
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	_cancel()
	var my_gen := _gen
	_snap.texture = ImageTexture.create_from_image(img)
	_snap.modulate.a = 1.0
	_snap.visible = true
	_rect.color.a = 0.0
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_snap, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func():
		if my_gen == _gen:
			_snap.visible = false
			_snap.texture = null
	)


func _fade_target(node: CanvasItem) -> CanvasItem:
	if node == null:
		return null
	var vpc := node.get_node_or_null("ViewportContainer") as CanvasItem
	return vpc if vpc != null else node


func fade_in_node(node: CanvasItem, duration: float = 0.22) -> void:
	if node == null or DisplayServer.get_name() == "headless":
		return
	var target := _fade_target(node)
	target.modulate.a = 0.0
	var tw := node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(target, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func fade_out_free(node: CanvasItem, duration: float = 0.18) -> void:
	if not is_instance_valid(node):
		return
	if DisplayServer.get_name() == "headless":
		node.queue_free()
		return
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var target := _fade_target(node)
	var tw := node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(target, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(node):
			node.queue_free()
	)
