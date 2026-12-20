extends Control
## PSD-faithful 5080x2160 panoramic carriage with live animated CabinPlayer (Metro-Metro-content),
## native MULTIPLY trade-window glass, strict info-screen clipping rects, and auto-pan + walk interaction.

const LAYOUT_PATH := "res://content/carriage_psd_layout.json"
const TEX_DIR := "res://assets/textures/ui_carriage/"
const OUTLINE_SHADER := preload("res://assets/shaders/shop_item_outline.gdshader")

const COLOR_HOVER_INK := Color("342743")
const MARQUEE_SPEED := 95.0
const DRAG_THRESHOLD_PX := 12.0
const CAM_OPEN_THRESHOLD := 38.0

var home: Control
var state: RefCounted
var _layout: Dictionary = {}

## Horizontal distance from view center before keyboard walking moves the camera (3840-wide canvas).
@export_range(0, 1600, 1) var camera_dead_zone := 216.0
@export_range(1.0, 30.0, 0.1) var easing := 10.0
var camera_x := 0.0
var target_x := 0.0
var max_scroll_x := 1240.0
var dragging := false
var _press_origin := Vector2.ZERO
var _drag_moved := false
var _news_offset := 1226.0
var _toast_timer := 0.0

# Auto-pan & walk-to-interact state
var _auto_walking := false
var _walk_target_x := 2102.0
var _pending_action: Callable = Callable()
var _pending_cam_target := 0.0
var _pending_elapsed := 0.0
var _pending_min_delay := 0.16

var _f_led_center_60: FontVariation
var _f_led_side_48: FontVariation
var _f_hover_36: FontVariation
var _f_settings_48: FontVariation

var _bg_outer: TextureRect
var _world: Control
var _art_layers: Control
var _desk_supplies: Control
var _fg_layer: Control
var _player: CharacterBody2D
var _left_clip: Control
var _center_clip: Control
var _right_clip: Control
var _news_label: Label
var _center_shadow: Label
var _center_label: Label
var _power_label: Label
var _hits_layer: Control
var _hover_layer: Control
var _toast_label: Label
var _settings_btn: TextureButton

var _furniture_nodes: Dictionary = {}
var _hover_labels: Dictionary = {}


func _ready() -> void:
	_load_layout()
	_ensure_fonts()
	max_scroll_x = float(_layout.get("max_scroll_x", 1240.0))

	var r := $ViewportContainer/Viewport/Root3840
	_bg_outer = r.get_node("BgOuter") as TextureRect
	_world = r.get_node("CarriageWorld")
	_art_layers = _world.get_node("ArtLayers")
	_desk_supplies = _world.get_node("DeskSupplies")
	_fg_layer = _world.get_node("ForegroundLayer")
	_player = _world.get_node("PlayerLayer/Player") as CharacterBody2D
	_left_clip = _world.get_node("LedLayer/LeftClip")
	_center_clip = _world.get_node("LedLayer/CenterClip")
	_right_clip = _world.get_node("LedLayer/RightClip")
	_news_label = _left_clip.get_node("NewsLabel") as Label
	_center_shadow = _center_clip.get_node("CenterShadow") as Label
	_center_label = _center_clip.get_node("CenterLabel") as Label
	_power_label = _right_clip.get_node("PowerLabel") as Label
	_hits_layer = _world.get_node("HitsLayer")
	_hover_layer = _world.get_node("HoverLabelsLayer")
	_toast_label = r.get_node("ToastLabel") as Label
	_settings_btn = r.get_node("SettingsBtn") as TextureButton

	# Disable player's direct physics input loop so this controller coordinates keyboard + auto-walk cleanly
	if _player != null:
		_player.set_physics_process(false)

	_apply_led_clip_rects()
	_apply_fonts()
	_build_layers()

	_settings_btn.pressed.connect(func():
		if home != null and home.has_method("show_settings"):
			home.show_settings()
	)

	var da := r.get_node("DarkAngle") as TextureRect
	var da_ops: Array = _layout.get("dark_angle_opacities", [0.6, 0.6])
	if da.material is ShaderMaterial and da_ops.size() >= 2:
		(da.material as ShaderMaterial).set_shader_parameter("opacity_a", float(da_ops[0]))
		(da.material as ShaderMaterial).set_shader_parameter("opacity_b", float(da_ops[1]))

	_apply_camera()


func configure(owner_home: Control, message: String = "") -> void:
	home = owner_home
	state = owner_home.state
	if not is_node_ready():
		await ready
	_build_hotspots()
	refresh_dynamic(message)


func capture_view() -> Dictionary:
	return {
		"player_x": _player.position.x if _player != null else 2102.0,
		"flip_h": _player.art.flip_h if _player != null else false,
		"camera_x": camera_x,
		"target_x": target_x,
	}


func restore_view(saved: Dictionary) -> void:
	if saved.is_empty():
		return
	if _player != null and saved.has("player_x"):
		_player.position.x = float(saved.player_x)
		_player.art.flip_h = bool(saved.get("flip_h", false))
	if saved.has("camera_x"):
		camera_x = clampf(float(saved.camera_x), 0.0, max_scroll_x)
		target_x = clampf(float(saved.get("target_x", camera_x)), 0.0, max_scroll_x)
		_apply_camera()


func _load_layout() -> void:
	if not FileAccess.file_exists(LAYOUT_PATH):
		return
	var text := FileAccess.get_file_as_string(LAYOUT_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_layout = parsed


func _apply_led_clip_rects() -> void:
	var rects: Dictionary = _layout.get("rects", {})
	if rects.has("led_clip_left"):
		var rl := _rect_from(rects["led_clip_left"])
		_left_clip.position = rl.position
		_left_clip.size = rl.size
		_news_label.size.y = rl.size.y
	if rects.has("led_clip_center"):
		var rc := _rect_from(rects["led_clip_center"])
		_center_clip.position = rc.position
		_center_clip.size = rc.size
	if rects.has("led_clip_right"):
		var rr := _rect_from(rects["led_clip_right"])
		_right_clip.position = rr.position
		_right_clip.size = rr.size


func _make_font(path: String, size_px: int, tracking_em_1000: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(path) as Font
	fv.spacing_glyph = roundi(float(size_px) * float(tracking_em_1000) / 1000.0)
	return fv


func _ensure_fonts() -> void:
	if _f_led_center_60 != null:
		return
	const BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
	const MED := "res://assets/fonts/NotoSansSC-Medium.ttf"
	_f_led_center_60 = _make_font(BOLD, 60, 100)
	_f_led_side_48 = _make_font(MED, 48, 100)
	_f_hover_36 = _make_font(MED, 36, 100)
	_f_settings_48 = _make_font(BOLD, 48, 25)


func _apply_fonts() -> void:
	_center_shadow.add_theme_font_override("font", _f_led_center_60)
	_center_shadow.add_theme_font_size_override("font_size", 60)
	_center_label.add_theme_font_override("font", _f_led_center_60)
	_center_label.add_theme_font_size_override("font_size", 60)

	_news_label.add_theme_font_override("font", _f_led_side_48)
	_news_label.add_theme_font_size_override("font_size", 48)
	_power_label.add_theme_font_override("font", _f_led_side_48)
	_power_label.add_theme_font_size_override("font_size", 48)
	_toast_label.add_theme_font_override("font", _f_led_side_48)
	_toast_label.add_theme_font_size_override("font_size", 48)

	var settings_lbl := _settings_btn.get_node("SettingsLabel") as Label
	settings_lbl.add_theme_font_override("font", _f_settings_48)
	settings_lbl.add_theme_font_size_override("font_size", 48)


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _rect_from(arr: Array) -> Rect2:
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


func _tex(fname: String) -> Texture2D:
	return load(TEX_DIR + fname) as Texture2D


func _add_layer(parent: Control, node_name: String, fname: String, r: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = node_name
	tr.texture = _tex(fname)
	tr.position = r.position
	tr.size = r.size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func _build_layers() -> void:
	_clear(_art_layers)
	_clear(_fg_layer)
	_furniture_nodes.clear()

	var rects: Dictionary = _layout.get("rects", {})
	var layers: Dictionary = rects.get("layers", {})
	var pano_sz: Array = _layout.get("panorama_size", [5080, 2160])
	var full_rect := Rect2(0, 0, float(pano_sz[0]), float(pano_sz[1]))

	_add_layer(_art_layers, "CarriageBase", "carriage_base.png", full_rect)

	# trade_window split: native MULTIPLY glass fill + NORMAL crisp 6px stroke so background texture shows through!
	if layers.has("trade_window"):
		var tw_rect := _rect_from(layers["trade_window"])
		var tw_fill := _add_layer(_art_layers, "TradeWindowFill", "trade_window_fill.png", tw_rect)
		var mul_mat := CanvasItemMaterial.new()
		mul_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		tw_fill.material = mul_mat
		tw_fill.modulate = Color(0.70, 0.70, 0.70, 1.0)
		var tw_stroke := _add_layer(_art_layers, "TradeWindowStroke", "trade_window_stroke.png", tw_rect)
		_furniture_nodes["trade_window"] = tw_stroke

	if layers.has("seat_group"):
		_add_layer(_art_layers, "SeatGroup", "seat_group.png", _rect_from(layers["seat_group"]))
	if layers.has("wall_screen"):
		_furniture_nodes["wall_screen"] = _add_layer(_art_layers, "WallScreen", "wall_screen.png", _rect_from(layers["wall_screen"]))
	if layers.has("main_door"):
		_furniture_nodes["main_door"] = _add_layer(_art_layers, "MainDoor", "main_door.png", _rect_from(layers["main_door"]))
	if layers.has("locker"):
		_furniture_nodes["locker"] = _add_layer(_art_layers, "Locker", "locker.png", _rect_from(layers["locker"]))
	if layers.has("charging"):
		_furniture_nodes["charging"] = _add_layer(_art_layers, "Charging", "charging.png", _rect_from(layers["charging"]))
	if layers.has("desk"):
		_furniture_nodes["desk"] = _add_layer(_art_layers, "Desk", "desk.png", _rect_from(layers["desk"]))
	if layers.has("laptop"):
		_furniture_nodes["laptop"] = _add_layer(_art_layers, "Laptop", "laptop.png", _rect_from(layers["laptop"]))
	if layers.has("bag"):
		_furniture_nodes["bag"] = _add_layer(_art_layers, "Bag", "bag.png", _rect_from(layers["bag"]))
	if layers.has("bed"):
		_furniture_nodes["bed"] = _add_layer(_art_layers, "Bed", "bed.png", _rect_from(layers["bed"]))

	_add_layer(_fg_layer, "FrontOverlay", "front_overlay.png", full_rect)


func _make_hover_label(key: String, text_str: String, pos: Vector2, width: float = 280.0) -> Label:
	var lbl := Label.new()
	lbl.name = "HoverLabel_" + key
	lbl.text = text_str
	lbl.position = pos
	lbl.size = Vector2(width, 48.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.visible = false
	lbl.add_theme_font_override("font", _f_hover_36)
	lbl.add_theme_font_size_override("font_size", 36)
	lbl.add_theme_color_override("font_color", COLOR_HOVER_INK)
	lbl.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.85))
	lbl.add_theme_constant_override("outline_size", 8)
	_hover_layer.add_child(lbl)
	return lbl


func _build_hotspots() -> void:
	_clear(_hits_layer)
	_clear(_hover_layer)
	_hover_labels.clear()

	var rects: Dictionary = _layout.get("rects", {})
	var hits: Dictionary = rects.get("hits", {})
	var hlabels: Dictionary = _layout.get("hover_labels", {})

	# Overlapping smaller hotspots (desk, laptop, bag) come AFTER larger ones (main_door) for clean z-order hit testing
	var specs := [
		["wall_screen", func(): home.show_skills("")],
		["main_door", func(): home.use_hotspot("gear")],
		["trade_window", func(): home.use_hotspot("trade")],
		["bed", func(): home.use_hotspot("rest")],
		["charging", func(): _on_charging_clicked()],
		["locker", func(): home.use_hotspot("locker")],
		["desk", func(): _on_desk_clicked()],
		["laptop", func(): home.show_computer()],
		["bag", func(): home.use_hotspot("bag")],
	]

	for spec in specs:
		var key: String = spec[0]
		var cb: Callable = spec[1]
		if not hits.has(key):
			continue
		var hr := _rect_from(hits[key])

		if hlabels.has(key):
			var hl_meta: Dictionary = hlabels[key]
			var lr := _rect_from(hl_meta["rect"])
			var w := maxf(lr.size.x + 60.0, 160.0)
			_hover_labels[key] = _make_hover_label(key, str(hl_meta["text"]), Vector2(lr.get_center().x - w * 0.5, lr.position.y - 6.0), w)
		elif key == "trade_window":
			_hover_labels[key] = _make_hover_label(key, "交易", Vector2(hr.get_center().x - 100.0, hr.position.y - 52.0), 200.0)
		elif key == "desk":
			_hover_labels[key] = _make_hover_label(key, "餐桌补给", Vector2(hr.position.x + 40.0, hr.position.y - 62.0), 240.0)

		var btn := Button.new()
		btn.name = "Hit_" + key
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.position = hr.position
		btn.size = hr.size
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		btn.add_theme_stylebox_override("normal", empty)
		btn.add_theme_stylebox_override("hover", empty)
		btn.add_theme_stylebox_override("pressed", empty)
		btn.mouse_entered.connect(_on_hotspot_hover.bind(key, true))
		btn.mouse_exited.connect(_on_hotspot_hover.bind(key, false))
		btn.gui_input.connect(_on_hotspot_gui_input.bind(key, cb))
		_hits_layer.add_child(btn)


func _on_hotspot_hover(key: String, entered: bool) -> void:
	if _hover_labels.has(key):
		(_hover_labels[key] as Label).visible = entered
	if _furniture_nodes.has(key):
		var node := _furniture_nodes[key] as TextureRect
		node.modulate = Color(1.08, 1.06, 1.02, 1.0) if entered else Color.WHITE


func _on_hotspot_gui_input(event: InputEvent, key: String, callback: Callable) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			_press_origin = event.global_position
			_drag_moved = false
		else:
			var was_click := not _drag_moved
			dragging = false
			if was_click and callback.is_valid():
				start_interact(key, callback)


func start_interact(key: String, callback: Callable) -> void:
	var wt: Dictionary = _layout.get("walk_targets", {})
	var spec: Dictionary = wt.get(key, {})
	if spec.is_empty():
		callback.call()
		return
	target_x = clampf(float(spec.get("camera_x", camera_x)), 0.0, max_scroll_x)
	_walk_target_x = float(spec.get("player_x", _player.position.x if _player != null else 2102.0))
	_auto_walking = true
	_pending_action = callback
	_pending_cam_target = target_x
	_pending_elapsed = 0.0
	_pending_min_delay = 0.14


func trigger_pending_immediately() -> void:
	if _pending_action.is_valid():
		var act := _pending_action
		_pending_action = Callable()
		camera_x = _pending_cam_target
		_apply_camera()
		act.call()


func _on_charging_clicked() -> void:
	if home == null or state == null:
		return
	if state.has_charger(state.station):
		home.show_charger("")
	else:
		home.show_battery_charger("")


func _on_desk_clicked() -> void:
	if home == null or state == null:
		return
	var w_cnt: int = state.supply_count("water")
	var r_cnt: int = state.supply_count("ration")
	if not state.drank_today and w_cnt > 0:
		home.use_supply("water")
	elif not state.ate_today and r_cnt > 0:
		home.use_supply("ration")
	elif state.drank_today and state.ate_today:
		show_toast("今日已喝水并进食。")
	else:
		show_toast("桌上补给不足，可前往右侧交易窗口购买。")


func _build_desk_supplies() -> void:
	_clear(_desk_supplies)
	for stale_name in ["HoverLabel_desk_water", "HoverLabel_desk_ration"]:
		var stale := _hover_layer.get_node_or_null(stale_name)
		if stale != null:
			_hover_layer.remove_child(stale)
			stale.queue_free()
	if state == null:
		return
	var rects: Dictionary = _layout.get("rects", {})
	var w_cnt: int = state.supply_count("water")
	var r_cnt: int = state.supply_count("ration")

	if w_cnt > 0 and rects.has("desk_water"):
		var wr := _rect_from(rects["desk_water"])
		var label_txt := "已喝水 · 余 %d" % w_cnt if state.drank_today else "喝水 · %d" % w_cnt
		_add_desk_item("water", "res://assets/textures/temp/items/water_bottle.png", wr, label_txt, not state.drank_today, func():
			home.use_supply("water")
		)

	if r_cnt > 0 and rects.has("desk_ration"):
		var rr := _rect_from(rects["desk_ration"])
		var label_txt := "已进食 · 余 %d" % r_cnt if state.ate_today else "进食 · %d" % r_cnt
		_add_desk_item("ration", "res://assets/textures/temp/items/ration.png", rr, label_txt, not state.ate_today, func():
			home.use_supply("ration")
		)


func _add_desk_item(key: String, tex_path: String, bounds: Rect2, label_txt: String, active: bool, callback: Callable) -> void:
	var btn := Button.new()
	btn.name = "Desk_" + key
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.position = bounds.position
	btn.size = bounds.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.tooltip_text = label_txt

	var tr := TextureRect.new()
	tr.texture = load(tex_path) as Texture2D
	tr.size = bounds.size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	mat.set_shader_parameter("outline_color", Color("14181e"))
	mat.set_shader_parameter("outline_px", 3.0)
	mat.set_shader_parameter("item_alpha", 1.0 if active else 0.55)
	tr.material = mat
	btn.add_child(tr)

	var hl := _make_hover_label("desk_" + key, label_txt, Vector2(bounds.get_center().x - 140.0, bounds.position.y - 54.0), 280.0)
	btn.mouse_entered.connect(func():
		hl.visible = true
		tr.modulate = Color(1.08, 1.06, 1.02, 1.0)
	)
	btn.mouse_exited.connect(func():
		hl.visible = false
		tr.modulate = Color.WHITE
	)
	btn.gui_input.connect(_on_hotspot_gui_input.bind("desk", callback))
	_desk_supplies.add_child(btn)


func _energy_str(amount: float) -> String:
	if home != null and home.has_method("energy_text"):
		return home.energy_text(amount)
	var r := snappedf(amount, 0.1)
	return str(roundi(r)) if is_equal_approx(r, roundf(r)) else str(r)


func refresh_dynamic(message: String = "") -> void:
	if state == null:
		return
	var station_txt := "当前位于： %s" % state.station
	_center_shadow.text = station_txt
	_center_label.text = station_txt

	var debt_txt := ("  欠费 %s度" % _energy_str(state.debt)) if state.debt > 0.0 else ""
	_power_label.text = "车内电源： %s/%d度    账户余额： %s度%s" % [
		_energy_str(state.car_power),
		int(state.CAR_CAPACITY),
		_energy_str(state.account),
		debt_txt,
	]

	var news_flat := str(state.news()).replace("\n", "  ·  ")
	_news_label.text = "%s %s  ·  %s    " % [state.date_text(), state.weather(), news_flat]
	_news_label.size.x = maxf(1600.0, _f_led_side_48.get_string_size(_news_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x + 80.0)

	_build_desk_supplies()
	if not message.is_empty():
		show_toast(message)


func show_toast(message: String) -> void:
	_toast_label.text = message
	_toast_label.visible = not message.is_empty()
	_toast_timer = 4.0 if not message.is_empty() else 0.0


func pan_by(pixels: float) -> void:
	target_x = clampf(target_x + pixels, 0.0, max_scroll_x)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			_press_origin = event.global_position
			_drag_moved = false
		else:
			dragging = false
		accept_event()


func _input(event: InputEvent) -> void:
	if not dragging:
		return
	if event is InputEventMouseMotion:
		if not _drag_moved and event.global_position.distance_to(_press_origin) > DRAG_THRESHOLD_PX:
			_drag_moved = true
			_auto_walking = false
			_pending_action = Callable()
		if _drag_moved:
			pan_by(-event.relative.x * 3.0)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false


func _process(delta: float) -> void:
	var can_manual_input: bool = home == null or (home.screen == "cabin" and not is_instance_valid(home.active_overlay_ui))

	# Player walking (manual keyboard OR auto-walk to clicked hotspot)
	if _player != null:
		var axis := 0.0
		if can_manual_input:
			var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
			var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
			if left or right:
				axis = float(right) - float(left)
				_auto_walking = false
				_pending_action = Callable()
		if _auto_walking and can_manual_input and axis == 0.0:
			var diff := _walk_target_x - _player.position.x
			if absf(diff) <= 10.0:
				_auto_walking = false
				axis = 0.0
			else:
				axis = signf(diff)
				var max_step := absf(diff) / maxf(delta * _player.walk_speed, 0.001)
				axis *= minf(1.0, max_step)
		_player.walk(axis, delta)
		if _player.walking and not _auto_walking and not dragging:
			var centered := _player.position.x - _world.get_viewport_rect().size.x * 0.5
			target_x = clampf(clampf(target_x, centered - camera_dead_zone, centered + camera_dead_zone), 0.0, max_scroll_x)

	# Smooth camera pan
	camera_x = lerpf(camera_x, target_x, 1.0 - exp(-easing * delta))
	_apply_camera()

	# Open pending UI when camera pan is nearly complete (per user instruction)
	if can_manual_input and _pending_action.is_valid():
		_pending_elapsed += delta
		if _pending_elapsed >= _pending_min_delay and absf(camera_x - _pending_cam_target) <= CAM_OPEN_THRESHOLD:
			var act := _pending_action
			_pending_action = Callable()
			act.call()

	# Smooth LED marquee scroll inside exact 矩形 1 拷贝 clip bounds
	if _news_label != null and not _news_label.text.is_empty():
		var clip_w := _left_clip.size.x
		var travel := _news_label.size.x + clip_w
		_news_offset += MARQUEE_SPEED * delta
		if _news_offset > travel:
			_news_offset = 0.0
		_news_label.position.x = clip_w - _news_offset

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_label != null:
			_toast_label.visible = false


func _apply_camera() -> void:
	if _world != null:
		_world.position.x = -camera_x
	if _bg_outer != null:
		_bg_outer.position.x = -camera_x * 0.25
