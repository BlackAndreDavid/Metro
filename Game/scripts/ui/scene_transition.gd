extends CanvasLayer
## Global fade-out / fade-in transition layer for scene & page switches.
## Zero-blocking in headless mode so automated tests keep synchronous semantics.

const SoundEvents = preload("res://scripts/core/sound_events.gd")
const CABIN_ASSETS_PATH := "res://resources/cabin_shared_assets.tres"

signal cabin_preload_finished

var _rect: ColorRect
var _snap: TextureRect
var _tween: Tween
var _gen := 0
var _cabin_requested := false
var _cabin_assets: Resource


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


func _cancel() -> void:
	_gen += 1
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func preload_cabin_assets() -> void:
	if _cabin_assets == null and not _cabin_requested and DisplayServer.get_name() != "headless":
		# The manifest contains imported art and fonts. Scene construction stays on the main thread.
		_cabin_requested = ResourceLoader.load_threaded_request(CABIN_ASSETS_PATH, "Resource", true) == OK
		if _cabin_requested:
			collect_cabin_preload()


func wait_for_cabin_assets() -> bool:
	preload_cabin_assets()
	if _cabin_requested:
		await cabin_preload_finished
	return _cabin_assets != null


func collect_cabin_preload() -> void:
	var status := ResourceLoader.load_threaded_get_status(CABIN_ASSETS_PATH)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(CABIN_ASSETS_PATH)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_cabin_assets = ResourceLoader.load_threaded_get(CABIN_ASSETS_PATH)
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		ResourceLoader.load_threaded_get(CABIN_ASSETS_PATH)
	_cabin_requested = false
	cabin_preload_finished.emit()


func fade_to_scene(path: String, duration: float = 0.22, prepared_scene: PackedScene = null) -> Error:
	SoundEvents.play("scene_transition")
	if DisplayServer.get_name() == "headless":
		return get_tree().change_scene_to_file(path)
	_cancel()
	var my_gen := _gen
	_snap.visible = false
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_tween = create_tween()
	_tween.tween_property(_rect, "color:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _tween.finished
	if my_gen != _gen:
		return ERR_SKIP
	var error := get_tree().change_scene_to_packed(prepared_scene) if prepared_scene != null else get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	if my_gen != _gen:
		return error
	_tween = create_tween()
	_tween.tween_property(_rect, "color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _tween.finished
	if my_gen == _gen:
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return error


func capture_crossfade(duration: float = 0.22) -> void:
	if DisplayServer.get_name() == "headless":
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
