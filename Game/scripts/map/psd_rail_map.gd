extends Control
## PSD-faithful interactive Shanghai Metro map viewport with pan, zoom, and station focus.

const Rail = preload("res://scripts/cabin_map.gd")

signal station_clicked(station: String)
signal view_updated

const LAYOUT_PATH := "res://content/metro_psd_layout.json"
const SELECTED_BADGE_TEX := preload("res://assets/textures/ui_metro_map/selected_badge.png")
const BASE_SCALE := 1.0 / 3.0
const FOCUS_ZOOM := 1.0
const MIN_ZOOM := 0.45
const MAX_ZOOM := 2.20
const DRAG_THRESHOLD := 6.0
const MAP_WORLD_BOUNDS := Rect2(-3596, -311, 8023, 6275)

var layout: Dictionary = {}
var stations_meta: Dictionary = {}
var interactive_stations: Array[String] = []
var current_station := ""
var selected_station := ""
var zoom := FOCUS_ZOOM

var map_world: Node2D
var highlight_groups: Dictionary = {}
var current_marker: Node2D
var open_pulse_layer: Node2D
var selected_badge: NinePatchRect
var hotspots_layer: Control

var _focus_tween: Tween
var _badge_tween: Tween
var _pulse_time := 0.0
var _drag_active := false
var _drag_moved := 0.0
var _drag_last := Vector2.ZERO
var _was_dragged := false
var _blocked_rects: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = true


func setup_psd(location: String, destination: String, blocked_ui_rects: Array = []) -> void:
	_blocked_rects = blocked_ui_rects
	current_station = location
	selected_station = destination
	_load_layout()
	_rebuild_layers()
	_update_visual_state()
	var focus_target := selected_station if not selected_station.is_empty() else current_station
	if not focus_target.is_empty():
		focus_station(focus_target, false)
	view_updated.emit()


func set_selected(destination: String, animate: bool = true) -> void:
	selected_station = destination
	_update_visual_state()
	if not selected_station.is_empty():
		focus_station(selected_station, animate)
	view_updated.emit()


func set_current(location: String) -> void:
	current_station = location
	_update_visual_state()
	view_updated.emit()


func focus_station(station: String, animate: bool = true) -> void:
	if map_world == null or not stations_meta.has(station):
		return
	var meta: Dictionary = stations_meta[station]
	var psd_center := Vector2(float(meta.center[0]), float(meta.center[1]))
	var view_center_arr: Array = layout.get("map_viewport_psd_center", [1329.0, 1080.0])
	var view_center := Vector2(float(view_center_arr[0]), float(view_center_arr[1])) * BASE_SCALE
	var target_zoom := FOCUS_ZOOM
	var target_scale := Vector2.ONE * (target_zoom * BASE_SCALE)
	var target_pos := _clamp_world_position(view_center - psd_center * target_scale, target_zoom)

	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()

	if not animate:
		zoom = target_zoom
		map_world.scale = target_scale
		map_world.position = target_pos
		view_updated.emit()
		return

	_focus_tween = create_tween()
	_focus_tween.set_parallel(true)
	_focus_tween.set_trans(Tween.TRANS_CUBIC)
	_focus_tween.set_ease(Tween.EASE_OUT)
	_focus_tween.tween_property(self, "zoom", target_zoom, 0.36)
	_focus_tween.tween_property(map_world, "scale", target_scale, 0.36)
	_focus_tween.tween_property(map_world, "position", target_pos, 0.36)


const LEFT_LABEL_STATIONS := ["复旦大学", "国权路", "江浦路"]

func get_selected_screen_pos() -> Vector2:
	if map_world == null or selected_station.is_empty() or not stations_meta.has(selected_station):
		return Vector2(-1, -1)
	var meta: Dictionary = stations_meta[selected_station]
	var psd_pos := Vector2(float(meta.center[0]), float(meta.center[1]))
	if meta.has("badge_rect"):
		var br: Array = meta.badge_rect
		# Anchor connector line right on the outer right edge midpoint of the exact station badge
		psd_pos = Vector2(float(br[0]) + float(br[2]), float(br[1]) + float(br[3]) * 0.5)
	elif selected_badge != null and selected_badge.visible:
		psd_pos += Vector2(54.0, 0.0) if selected_station in LEFT_LABEL_STATIONS else Vector2(228.5, 0.0)
	return map_world.position + psd_pos * map_world.scale


func get_connector_target_pos() -> Vector2:
	var target_arr: Array = layout.get("connector_target_psd", [2701.0, 200.0])
	return Vector2(float(target_arr[0]), float(target_arr[1])) * BASE_SCALE


func is_interactive_station(station: String) -> bool:
	return station in interactive_stations


func get_station_en_name(station: String) -> String:
	if stations_meta.has(station):
		return str(stations_meta[station].get("en_name", ""))
	return ""


func _process(delta: float) -> void:
	_pulse_time += delta
	if open_pulse_layer != null and is_visible_in_tree():
		open_pulse_layer.queue_redraw()
	if _focus_tween != null and _focus_tween.is_valid() and _focus_tween.is_running():
		view_updated.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var pos := get_local_mouse_position()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _is_point_blocked(pos) or not Rect2(Vector2.ZERO, size).has_point(pos):
					return
				_drag_active = true
				_drag_moved = 0.0
				_drag_last = pos
				_was_dragged = false
			else:
				if _drag_active:
					_drag_active = false
					if _was_dragged:
						get_viewport().set_input_as_handled()
						call_deferred("_clear_drag_flag")
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _is_point_blocked(pos) or not Rect2(Vector2.ZERO, size).has_point(pos):
				return
			var factor := 1.12 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else (1.0 / 1.12)
			_zoom_at(pos, clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM))
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag_active:
		var mm := event as InputEventMouseMotion
		var pos := get_local_mouse_position()
		var delta := pos - _drag_last
		_drag_last = pos
		if delta.length() > 0.0:
			if _focus_tween != null and _focus_tween.is_valid():
				_focus_tween.kill()
			_drag_moved += delta.length()
			if _drag_moved >= DRAG_THRESHOLD:
				_was_dragged = true
				get_viewport().set_input_as_handled()
			map_world.position = _clamp_world_position(map_world.position + delta, zoom)
			view_updated.emit()


func _clear_drag_flag() -> void:
	_was_dragged = false


func _is_point_blocked(pos: Vector2) -> bool:
	for rect in _blocked_rects:
		if rect.has_point(pos):
			return true
	return false


func _zoom_at(cursor: Vector2, new_zoom: float) -> void:
	if map_world == null or is_equal_approx(new_zoom, zoom):
		return
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	var old_scale := map_world.scale
	var new_scale := Vector2.ONE * (new_zoom * BASE_SCALE)
	var world_pt := (cursor - map_world.position) / old_scale
	zoom = new_zoom
	map_world.scale = new_scale
	map_world.position = _clamp_world_position(cursor - world_pt * new_scale, new_zoom)
	view_updated.emit()


func _clamp_world_position(pos: Vector2, zoom_val: float) -> Vector2:
	var vp_rect_arr: Array = layout.get("map_viewport_psd_rect", [24, 13, 2610, 2134])
	var vp := Rect2(
		float(vp_rect_arr[0]) * BASE_SCALE,
		float(vp_rect_arr[1]) * BASE_SCALE,
		float(vp_rect_arr[2]) * BASE_SCALE,
		float(vp_rect_arr[3]) * BASE_SCALE
	)
	var s := zoom_val * BASE_SCALE
	var map_min := MAP_WORLD_BOUNDS.position * s
	var map_max := MAP_WORLD_BOUNDS.end * s
	var min_x := vp.end.x - map_max.x
	var max_x := vp.position.x - map_min.x
	var min_y := vp.end.y - map_max.y
	var max_y := vp.position.y - map_min.y
	if min_x > max_x:
		pos.x = (min_x + max_x) * 0.5
	else:
		pos.x = clampf(pos.x, min_x, max_x)
	if min_y > max_y:
		pos.y = (min_y + max_y) * 0.5
	else:
		pos.y = clampf(pos.y, min_y, max_y)
	return pos


func _load_layout() -> void:
	if not layout.is_empty():
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	if raw is Dictionary:
		layout = raw
		stations_meta = layout.get("stations", {})
		interactive_stations.clear()
		for s in layout.get("interactive_stations", []):
			interactive_stations.append(str(s))


func _rebuild_layers() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	highlight_groups.clear()

	map_world = Node2D.new()
	map_world.name = "MapWorld"
	map_world.scale = Vector2.ONE * (zoom * BASE_SCALE)
	add_child(map_world)

	var layers: Dictionary = layout.get("layers", {})

	# 1. Grey base lines
	var grey_node := Node2D.new()
	grey_node.name = "LineGreyLayer"
	map_world.add_child(grey_node)
	_spawn_tiles(grey_node, layers.get("line_grey", []))

	# 2. Highlight lines (22 separate line groups, toggled by selected station lines)
	var hi_root := Node2D.new()
	hi_root.name = "HighlightLinesLayer"
	map_world.add_child(hi_root)
	var hi_dict: Dictionary = layers.get("highlight_lines", {})
	for line_key in hi_dict:
		var line_node := Node2D.new()
		line_node.name = "Line_%s" % str(line_key)
		line_node.visible = false
		hi_root.add_child(line_node)
		_spawn_tiles(line_node, hi_dict[line_key])
		highlight_groups[str(line_key)] = line_node

	# 3. Selected highlight badge (NinePatch stretched tightly around each station's calibrated label_rect!)
	selected_badge = NinePatchRect.new()
	selected_badge.name = "SelectedBadge"
	selected_badge.texture = SELECTED_BADGE_TEX
	selected_badge.patch_margin_left = 44
	selected_badge.patch_margin_right = 44
	selected_badge.patch_margin_top = 18
	selected_badge.patch_margin_bottom = 18
	selected_badge.modulate = Color(1, 1, 1, 0.80)
	selected_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selected_badge.visible = false
	map_world.add_child(selected_badge)

	# 4. Station symbols (03 站点符号)
	var sym_node := Node2D.new()
	sym_node.name = "StationSymbolsLayer"
	map_world.add_child(sym_node)
	_spawn_tiles(sym_node, layers.get("station_symbols", []))

	# 5. Station names (04 站名, PSD rasterized bilingual lettering)
	var names_node := Node2D.new()
	names_node.name = "StationNamesLayer"
	map_world.add_child(names_node)
	_spawn_tiles(names_node, layers.get("station_names", []))

	# 5.5. Pulsing beacons for all open interactive stations (under names so labels stay crisp)
	open_pulse_layer = Node2D.new()
	open_pulse_layer.name = "OpenStationsPulseLayer"
	open_pulse_layer.draw.connect(_draw_open_station_pulses)
	map_world.add_child(open_pulse_layer)

	# 6. Current station marker (subtle amber ring in PSD world coords)
	current_marker = Node2D.new()
	current_marker.name = "CurrentMarker"
	current_marker.draw.connect(_draw_current_marker)
	map_world.add_child(current_marker)

	# 7. Interactive station hotspots (only the 8 configured stations)
	hotspots_layer = Control.new()
	hotspots_layer.name = "HotspotsLayer"
	hotspots_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_world.add_child(hotspots_layer)
	for station in interactive_stations:
		if not stations_meta.has(station):
			continue
		var meta: Dictionary = stations_meta[station]
		var slug := str(meta.get("slug", station))
		var center := Vector2(float(meta.center[0]), float(meta.center[1]))
		_add_hotspot_button("Hit_%s" % slug, Rect2(center - Vector2(40.0, 32.0), Vector2(80.0, 64.0)), station)
		if meta.has("label_rect"):
			var lr: Array = meta.label_rect
			var label_rect := Rect2(float(lr[0]), float(lr[1]), float(lr[2]), float(lr[3]))
			_add_hotspot_button("Hit_%s_Label" % slug, label_rect, station)


func _add_hotspot_button(node_name: String, rect: Rect2, station: String) -> void:
	var hit := Button.new()
	hit.name = node_name
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.tooltip_text = station
	hit.position = rect.position
	hit.size = rect.size
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", _hover_style())
	hit.add_theme_stylebox_override("pressed", _hover_style())
	hit.pressed.connect(_on_hotspot_pressed.bind(station))
	hotspots_layer.add_child(hit)


func _hover_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1.0, 0.72, 0.25, 0.14)
	box.border_color = Color(1.0, 0.78, 0.32, 0.75)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	return box


func _spawn_tiles(parent: Node2D, tile_list: Array) -> void:
	for tile in tile_list:
		var tex := load(str(tile.texture)) as Texture2D
		if tex == null:
			continue
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = false
		sprite.position = Vector2(float(tile.rect[0]), float(tile.rect[1]))
		parent.add_child(sprite)


func _on_hotspot_pressed(station: String) -> void:
	if _was_dragged:
		return
	station_clicked.emit(station)


func _update_visual_state() -> void:
	var active_station := selected_station if not selected_station.is_empty() else current_station
	var active_lines: Array = Rail.station_lines(active_station) if not active_station.is_empty() else []
	for line_key in highlight_groups:
		var node: Node2D = highlight_groups[line_key]
		var line_num := int(line_key) if line_key.is_valid_int() else -1
		node.visible = (line_num in active_lines) and Rail.line_connected(line_num)

	if selected_badge != null:
		if not selected_station.is_empty() and stations_meta.has(selected_station):
			var meta: Dictionary = stations_meta[selected_station]
			if meta.has("badge_rect"):
				var br: Array = meta.badge_rect
				selected_badge.position = Vector2(float(br[0]), float(br[1]))
				selected_badge.size = Vector2(float(br[2]), float(br[3]))
			else:
				var c := Vector2(float(meta.center[0]), float(meta.center[1]))
				selected_badge.position = c - (Vector2(240.0, 48.0) if selected_station in LEFT_LABEL_STATIONS else Vector2(20.0, 48.0))
				selected_badge.size = Vector2(220.0, 96.0)
			selected_badge.pivot_offset = selected_badge.size * 0.5
			selected_badge.visible = true
			if _badge_tween != null and _badge_tween.is_valid():
				_badge_tween.kill()
			if DisplayServer.get_name() != "headless":
				selected_badge.scale = Vector2(0.88, 0.88)
				selected_badge.modulate.a = 0.0
				_badge_tween = create_tween().set_parallel(true)
				_badge_tween.tween_property(selected_badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				_badge_tween.tween_property(selected_badge, "modulate:a", 0.82, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			selected_badge.visible = false

	if current_marker != null:
		current_marker.queue_redraw()


func _draw_open_station_pulses() -> void:
	if interactive_stations.is_empty():
		return
	var wave := fmod(_pulse_time * 0.58, 1.0)
	var breathe := 0.5 + 0.5 * sin(_pulse_time * 3.6)
	var amber := Color("f7931e")
	var glow := Color("ffcb6b")
	for station in interactive_stations:
		if not stations_meta.has(station):
			continue
		var meta: Dictionary = stations_meta[station]
		var c := Vector2(float(meta.center[0]), float(meta.center[1]))
		var is_cur := (station == current_station)
		var is_sel := (station == selected_station)
		# Expanding ripple ring
		var ripple_r := lerpf(20.0, 62.0 if not is_cur else 70.0, wave)
		var ripple_a := (1.0 - wave) * (0.72 if not is_sel else 0.90)
		open_pulse_layer.draw_arc(c, ripple_r, 0.0, TAU, 40, Color(amber.r, amber.g, amber.b, ripple_a), 4.0, true)
		# Soft inner breathing halo + crisp blinking ring
		var ring_r := 25.0 + breathe * 4.5
		var ring_a := lerpf(0.32, 0.92, breathe)
		open_pulse_layer.draw_circle(c, ring_r + 6.0, Color(amber.r, amber.g, amber.b, ring_a * 0.22))
		open_pulse_layer.draw_arc(c, ring_r, 0.0, TAU, 40, Color(glow.r, glow.g, glow.b, ring_a), 3.5, true)


func _draw_current_marker() -> void:
	if current_station.is_empty() or not stations_meta.has(current_station):
		return
	var meta: Dictionary = stations_meta[current_station]
	var c := Vector2(float(meta.center[0]), float(meta.center[1]))
	current_marker.draw_arc(c, 42.0, 0.0, TAU, 48, Color(0.96, 0.72, 0.25, 0.9), 4.0, true)
	current_marker.draw_arc(c, 50.0, 0.0, TAU, 48, Color(0.96, 0.72, 0.25, 0.35), 3.0, true)
