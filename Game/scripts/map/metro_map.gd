extends "res://scripts/ui/ui_builder.gd"

const SoundEvents = preload("res://scripts/core/sound_events.gd")
const State = preload("res://scripts/cabin_state.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const AutoRepair = preload("res://scripts/auto_repair.gd")

const RADIATION := ["", "低", "中", "高"]
const TEXT_INK := Color("342b44")
const TEXT_DIM := Color("6a6275")
const TEXT_LIGHT := Color("d1d5d6")
const INFO_PANEL_BLOCK_RECT := Rect2(878.33, 18.33, 378.0, 682.0)
const BACK_BUTTON_BLOCK_RECT := Rect2(20.0, 14.0, 88.0, 38.0)

var state: RefCounted
var font_bold: Font
var font_medium: Font
var _f_title_bold_60: FontVariation
var _f_sub_med_24: FontVariation
var _f_header_bold_48: FontVariation
var _f_row_med_36: FontVariation
var _f_detail_med_24: FontVariation
var _f_outside_med_30: FontVariation
var _f_move_bold_60: FontVariation
var view: Control
var rail_map: Control
var connector_layer: Control
var screen := "map"
var selected_station := ""
var active := false
var cabin_news := false
var _source: WeakRef
var _resume: Callable
var _previous_scene: Node
var _source_process := Node.PROCESS_MODE_INHERIT
var _marquees: Dictionary = {}
var _tutorial_allows_travel := true
var _disabled_material := ShaderMaterial.new()
var emergency_panel: Control


func configure(source: Control, resume: Callable) -> void:
	_source = weakref(source)
	_resume = resume
	state = source.state
	source.tree_exiting.connect(queue_free)


func _ready() -> void:
	_ensure_fonts()
	# Preserve the PSD silhouette and replace the brown fill with neutral gray.
	_disabled_material.shader = Shader.new()
	_disabled_material.shader.code = "shader_type canvas_item; void fragment() { COLOR = vec4(vec3(0.36), COLOR.a); }"
	var ui_theme := Theme.new()
	ui_theme.default_font = font_medium
	theme = ui_theme


func _make_tracked_font(base: Font, size_px: float, tracking_em_1000: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = roundi(size_px * float(tracking_em_1000) / 1000.0)
	return fv


func _ensure_fonts() -> void:
	if font_bold != null and font_medium != null and _f_row_med_36 != null:
		return
	font_bold = load("res://assets/fonts/NotoSansSC-Bold.ttf") as Font
	font_medium = load("res://assets/fonts/NotoSansSC-Medium.ttf") as Font
	if font_bold == null:
		font_bold = load("res://assets/fonts/HarmonyOS_Sans_SC_Bold.ttf") as Font
	if font_medium == null:
		font_medium = load("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf") as Font
	# Exact 4K PSD tracking: 100 -> 4px @4K (~3.6px), 25 -> 1px @4K (~1.2px)
	_f_title_bold_60 = _make_tracked_font(font_bold, 60.0, 100)
	_f_sub_med_24 = _make_tracked_font(font_medium, 24.0, 25)
	_f_header_bold_48 = _make_tracked_font(font_bold, 48.0, 25)
	_f_row_med_36 = _make_tracked_font(font_medium, 36.0, 100)
	_f_detail_med_24 = _make_tracked_font(font_medium, 24.0, 100)
	_f_outside_med_30 = _make_tracked_font(font_medium, 30.0, 100)
	_f_move_bold_60 = _make_tracked_font(font_bold, 60.0, 25)


func _info_panel() -> Control:
	return view.get_node("InfoPanelViewportContainer/InfoPanelViewport/InfoPanel") as Control


func enter(destination: String = "", news_first: bool = false) -> void:
	if active:
		return
	_ensure_fonts()
	var source: Control = _source.get_ref()
	state = source.state
	if not is_inside_tree():
		source.get_tree().root.add_child(self)
	_previous_scene = get_tree().current_scene
	_source_process = source.process_mode
	source.hide()
	source.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().current_scene = self
	process_mode = Node.PROCESS_MODE_INHERIT
	active = true
	selected_station = destination
	cabin_news = news_first and source.screen == "cabin"
	show()
	if news_first:
		show_news()
	else:
		show_map()


func exit(message: String = "") -> void:
	if not active:
		return
	if is_instance_valid(emergency_panel): _close_emergency()
	active = false
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	var source: Control = _source.get_ref()
	if is_instance_valid(source):
		source.process_mode = _source_process
		source.show()
		get_tree().current_scene = _previous_scene
		_resume.call(message)


func begin_page(kind: String) -> void:
	if is_instance_valid(view):
		view.hide()
		remove_child(view)
		view.queue_free()
	_marquees.clear()
	screen = kind
	view = preload("res://scenes/map/network_page.tscn").instantiate()
	view.mouse_filter = MOUSE_FILTER_IGNORE
	view.name = "MapContent"
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func energy_text(amount: float) -> String:
	return str(snappedf(amount, 0.1))


func car_power_text() -> String:
	return "%s / %d 度" % [energy_text(state.car_power), State.CAR_CAPACITY]


func _unhandled_key_input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if is_instance_valid(emergency_panel):
			_close_emergency()
		elif screen == "news":
			close_news()
		else:
			exit()
		get_viewport().set_input_as_handled()


func close_news() -> void:
	if cabin_news: exit()
	else: show_map()


func show_news() -> void:
	show_map()
	SoundEvents.play("news_open")
	screen = "news"
	overlay(view, Color("171719bb"))
	var card := plate(view, Rect2(318, 107, 644, 506), Color("303033"), Color("746582"))
	card.name = "NewsCard"
	var title_lbl := label(card, "当日新闻", Rect2(28, 20, 430, 48), 30)
	title_lbl.add_theme_font_override("font", font_bold)
	var close_btn := action(card, "关闭", Rect2(550, 25, 66, 36), close_news)
	close_btn.add_theme_font_override("font", font_bold)
	var date_lbl := label(card, "%s    地面天气 · %s" % [state.date_text(), state.weather()], Rect2(28, 75, 522, 25), 16, MINT)
	date_lbl.add_theme_font_override("font", font_medium)
	plate(card, Rect2(28, 113, 588, 1), BORDER)
	var body_lbl := wrapped(card, state.news().replace("\n", "\n\n"), Rect2(28, 138, 588, 260), 21)
	body_lbl.name = "NewsBody"
	body_lbl.add_theme_font_override("font", font_medium)
	var confirm_btn := action(card, "关闭并查看线路图", Rect2(28, 427, 588, 47), show_map, true)
	confirm_btn.add_theme_font_override("font", font_bold)


func show_map() -> void:
	_ensure_fonts()
	Rail.reload_network()
	begin_page("map")

	rail_map = view.get_node("MapViewport/RailMap")
	connector_layer = view.get_node("ConnectorLayer")
	rail_map.station_clicked.connect(select_station)
	rail_map.view_updated.connect(_sync_connector)

	var jfx := preload("res://scripts/ui/juicy_button_fx.gd")
	var back_btn := view.get_node("BackButton") as Button
	_style_back_button(back_btn)
	jfx.bind(back_btn, [back_btn], 3.0, 1.06, 1.14)
	back_btn.pressed.connect(exit)

	var move_btn := _info_panel().get_node("MoveButton") as TextureButton
	jfx.bind(move_btn, [move_btn], 10.0, 1.04, 1.12)
	move_btn.pressed.connect(travel)
	var emergency := _info_panel().get_node("EmergencyButton") as Button
	_style_back_button(emergency)
	emergency.add_theme_font_size_override("font_size", 42)
	emergency.pressed.connect(_open_emergency)

	_apply_panel_fonts()
	_style_scrollbars()
	var blocked_rects: Array = [INFO_PANEL_BLOCK_RECT, BACK_BUTTON_BLOCK_RECT]
	rail_map.setup_psd(state.station, selected_station, blocked_rects)
	refresh_station_details()
	_sync_connector()


func _process(delta: float) -> void:
	if not active or not is_instance_valid(view):
		return
	# The comparison can finish while this map is still open.
	if screen == "map" and _tutorial_allows_travel != state.tutorial_allows_travel(selected_station):
		refresh_station_details()
	for key in _marquees:
		var m: Dictionary = _marquees[key]
		if not bool(m.get("active", false)):
			continue
		var a := m.get("a") as Label
		var b := m.get("b") as Label
		if not is_instance_valid(a) or not is_instance_valid(b):
			continue
		var pause_left := float(m.get("pause_left", 0.0))
		if pause_left > 0.0:
			m["pause_left"] = pause_left - delta
			continue
		var speed := float(m.get("speed", 90.0))
		var cycle := float(m.get("cycle", 100.0))
		var offset := float(m.get("offset", 0.0)) + speed * delta
		if offset >= cycle:
			offset = 0.0
			m["pause_left"] = float(m.get("pause", 1.2))
		m["offset"] = offset
		a.position.x = -offset
		b.position.x = cycle - offset


func _ensure_marquee_copy(parent_lbl: Label, copy_name: String, font: Font, font_size: int) -> Label:
	var lbl := parent_lbl.get_node_or_null(copy_name) as Label
	if lbl == null:
		lbl = Label.new()
		lbl.name = copy_name
		lbl.mouse_filter = MOUSE_FILTER_IGNORE
		parent_lbl.add_child(lbl)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", parent_lbl.get_theme_color("font_color"))
	if parent_lbl.has_theme_constant_override("outline_size"):
		lbl.add_theme_constant_override("outline_size", parent_lbl.get_theme_constant("outline_size"))
		lbl.add_theme_color_override("font_outline_color", parent_lbl.get_theme_color("font_outline_color"))
	lbl.text = parent_lbl.text
	return lbl


func _sync_marquee_label(lbl: Label, key: String, font: Font, font_size: int, speed: float, gap: float, pause_sec: float = 1.2) -> void:
	const TITLE_BOX_WIDTH := 800.0
	lbl.clip_contents = true
	lbl.clip_text = true
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	lbl.offset_left = 2792.0
	lbl.offset_right = 2792.0 + TITLE_BOX_WIDTH
	lbl.size.x = TITLE_BOX_WIDTH
	var outline_pad := float(lbl.get_theme_constant("outline_size")) if lbl.has_theme_constant_override("outline_size") else 0.0
	var text_w := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + outline_pad
	var avail_w := TITLE_BOX_WIDTH
	var a := _ensure_marquee_copy(lbl, "MarqueeA", font, font_size)
	var b := _ensure_marquee_copy(lbl, "MarqueeB", font, font_size)
	if text_w <= avail_w + 1.0:
		lbl.self_modulate.a = 1.0
		a.visible = false
		b.visible = false
		_marquees[key] = {"active": false}
		return
	var cycle := text_w + gap
	lbl.self_modulate.a = 0.0
	a.visible = true
	b.visible = true
	a.size = Vector2(text_w + 12.0, lbl.size.y)
	b.size = Vector2(text_w + 12.0, lbl.size.y)
	a.position = Vector2(0.0, 0.0)
	b.position = Vector2(cycle, 0.0)
	_marquees[key] = {
		"active": true,
		"a": a,
		"b": b,
		"cycle": cycle,
		"speed": speed,
		"pause": pause_sec,
		"pause_left": pause_sec,
		"offset": 0.0,
	}


func _style_back_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.16, 0.20, 0.88)
	normal.border_color = Color(0.55, 0.60, 0.68, 0.85)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.25, 0.31, 0.95)
	hover.border_color = Color(0.95, 0.72, 0.30, 0.95)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.10, 0.12, 0.15, 0.95)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_font_override("font", font_bold)
	btn.add_theme_font_size_override("font_size", 14)


func _style_scrollbars() -> void:
	var panel := _info_panel()
	for scroll_name in ["DemandScroll", "StockScroll"]:
		var sc := panel.get_node(scroll_name) as ScrollContainer
		var vbar := sc.get_v_scroll_bar()
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.18, 0.20, 0.24, 0.18)
		track.set_corner_radius_all(6)
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = Color(0.22, 0.22, 0.28, 0.50)
		grabber.set_corner_radius_all(6)
		vbar.add_theme_stylebox_override("scroll", track)
		vbar.add_theme_stylebox_override("grabber", grabber)
		vbar.add_theme_stylebox_override("grabber_highlight", grabber)
		vbar.add_theme_stylebox_override("grabber_pressed", grabber)
		vbar.custom_minimum_size = Vector2(14, 0)


func _apply_panel_fonts() -> void:
	var panel := _info_panel()
	(panel.get_node("StationTitle") as Label).add_theme_font_override("font", _f_title_bold_60)
	(panel.get_node("StationSubtitle") as Label).add_theme_font_override("font", _f_sub_med_24)
	for node_name in ["HeaderTrade", "HeaderSell", "HeaderFacility"]:
		(panel.get_node(node_name) as Label).add_theme_font_override("font", _f_header_bold_48)
	(panel.get_node("MoveLabel") as Label).add_theme_font_override("font", _f_move_bold_60)
	for node_name in ["FacilityName", "FacilityDetail", "RadiationTitle", "RadiationValue", "OutsideInfo"]:
		var lbl := panel.get_node(node_name) as Label
		lbl.add_theme_font_override("font", _f_row_med_36)
		lbl.add_theme_font_size_override("font_size", 36)


func _sync_connector() -> void:
	if not is_instance_valid(rail_map) or not is_instance_valid(connector_layer):
		return
	var start: Vector2 = rail_map.get_selected_screen_pos()
	var target: Vector2 = rail_map.get_connector_target_pos()
	connector_layer.update_endpoints(start, target, not selected_station.is_empty())


func _set_move_enabled(panel: Control, enabled: bool) -> void:
	var button := panel.get_node("MoveButton") as TextureButton
	button.disabled = not enabled
	button.material = null if enabled else _disabled_material
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	panel.get_node("RouteArrow").visible = enabled


func _open_emergency() -> void:
	if not active or screen != "map" or is_instance_valid(emergency_panel) or state.route_shortfall(selected_station) <= 0:
		return
	var panel := preload("res://scripts/ui/charging_overlay.gd").new()
	emergency_panel = panel
	panel.name = "EmergencyCharging"
	panel.configure(self, false, "", selected_station)
	panel.closed.connect(_close_emergency)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(panel)

func _close_emergency() -> void:
	if not is_instance_valid(emergency_panel): return
	emergency_panel.hide()
	emergency_panel.queue_free()
	emergency_panel = null
	view.process_mode = Node.PROCESS_MODE_INHERIT
	refresh_station_details()

func refresh_station_details() -> void:
	if not is_instance_valid(view):
		return
	_tutorial_allows_travel = state.tutorial_allows_travel(selected_station)
	var panel := _info_panel()
	var title_lbl := panel.get_node("StationTitle") as Label
	var sub_lbl := panel.get_node("StationSubtitle") as Label
	var demand_list := panel.get_node("DemandScroll/DemandList") as VBoxContainer
	var stock_list := panel.get_node("StockScroll/StockList") as VBoxContainer
	var fac_name := panel.get_node("FacilityName") as Label
	var fac_detail := panel.get_node("FacilityDetail") as Label
	var lightning := panel.get_node("LightningIcon") as TextureRect
	var rad_val := panel.get_node("RadiationValue") as Label
	var outside_lbl := panel.get_node("OutsideInfo") as Label
	var move_lbl := panel.get_node("MoveLabel") as Label
	var emergency := panel.get_node("EmergencyButton") as Button
	emergency.hide()

	_clear_children(demand_list)
	_clear_children(stock_list)

	if selected_station.is_empty():
		title_lbl.text = "当前站 · %s" % state.station
		var cur_en: String = rail_map.get_station_en_name(state.station) if is_instance_valid(rail_map) else ""
		sub_lbl.text = "%s - Click an interactive station on the map" % cur_en if not cur_en.is_empty() else "Click an interactive station on the map"
		_add_empty_row(demand_list, "点击左侧站点查看站内收购报价")
		_add_empty_row(stock_list, "点击左侧站点查看站内出售物品")
		fac_name.text = "当前停靠：%s" % state.station
		fac_detail.text = "充电站·可用" if state.has_charger(state.station) else "本站无充电站"
		lightning.visible = state.has_charger(state.station)
		rad_val.text = "—"
		outside_lbl.text = "可点击站点：四平路、抚顺路、江浦路、同济大学、国权路、江湾体育场、复旦大学、五角场\n左键拖动平移线路图，滚轮缩放视野"
		_set_move_enabled(panel, false)
		move_lbl.text = "选择目的地"
		_sync_marquee_label(title_lbl, "title", _f_title_bold_60, 60, 95.0, 140.0, 1.2)
		_sync_marquee_label(sub_lbl, "subtitle", _f_sub_med_24, 24, 72.0, 110.0, 1.2)
		return

	var line_nums := Rail.station_lines(selected_station)
	var cn_lines := PackedStringArray()
	var en_lines := PackedStringArray()
	for line_num in line_nums:
		cn_lines.append("%d号线" % line_num)
		en_lines.append("Line %d" % line_num)
	if line_nums.size() > 1:
		title_lbl.text = "%s - 可换乘%s" % [selected_station, "、".join(cn_lines)]
	elif line_nums.size() == 1:
		title_lbl.text = "%s - %s" % [selected_station, cn_lines[0]]
	else:
		title_lbl.text = selected_station

	var en_name: String = rail_map.get_station_en_name(selected_station) if is_instance_valid(rail_map) else ""
	var en_suffix := (" & ".join(en_lines) + " transfer available") if en_lines.size() > 1 else (" / ".join(en_lines))
	sub_lbl.text = ("%s - %s" % [en_name, en_suffix]) if not en_name.is_empty() else en_suffix

	var market := State.Markets.profile(selected_station)
	var demand := State.Markets.demand(selected_station)
	_populate_market_rows(demand_list, selected_station, demand, "demand", "满额")
	_populate_market_rows(stock_list, selected_station, market.stock, "stock", "售罄")

	var facility: String = "学校 · 汽修培训" if selected_station == AutoRepair.STATION else str(market.facility)
	if state.has_charger(selected_station):
		var stock: float = state.charger_stock(selected_station)
		fac_name.text = "充电站·可用 · " + facility
		fac_detail.text = "充电站停电" if state.is_blackout() else "可充电 %s 度。" % energy_text(stock)
		lightning.visible = true
		lightning.modulate = Color(1, 1, 1, 0.4) if state.is_blackout() else Color.WHITE
	else:
		fac_name.text = facility
		fac_detail.text = "本站无充电站"
		lightning.visible = false

	var info := Rail.station_info(selected_station)
	var rad_text: String = RADIATION[int(info.radiation)]
	rad_val.text = rad_text
	rad_val.add_theme_color_override("font_color", Color("8f2d2a") if int(info.radiation) >= 3 else TEXT_INK)

	var path := Rail.route(state.station, selected_station)
	var steps := maxi(0, path.size() - 1)
	var fare: int = steps * state.travel_cost_per_stop()
	var cost_text := "当前已停靠本站" if selected_station == state.station else ("行车耗电 · %d 度" % fare)
	if selected_station != state.station and steps == 0:
		cost_text = "线路暂未接通"
	outside_lbl.text = "遗址：%s\n%s" % [str(info.outside).replace("\n", " · "), cost_text]

	var caption := "移动到 %s" % selected_station
	if steps == 0:
		caption = "已在本站" if selected_station == state.station else "线路未接通"
	elif state.car_power < fare:
		caption = "车电不足 · 需%d度" % fare
		if _tutorial_allows_travel and fare <= State.CAR_CAPACITY:
			emergency.text = "应急补电  ·  还差 %s 度" % energy_text(fare - state.car_power)
			emergency.show()
	_set_move_enabled(panel, _tutorial_allows_travel and steps > 0 and state.car_power >= fare)
	move_lbl.text = caption
	_sync_marquee_label(title_lbl, "title", _f_title_bold_60, 60, 95.0, 140.0, 1.2)
	_sync_marquee_label(sub_lbl, "subtitle", _f_sub_med_24, 24, 72.0, 110.0, 1.2)


func _populate_market_rows(container: VBoxContainer, location: String, items: Dictionary, side: String, exhausted: String) -> void:
	if items.is_empty():
		_add_empty_row(container, "暂无交易条目")
		return
	for kind in items:
		var offer: Dictionary = state.market_offer(side, kind, location)
		if offer.is_empty():
			continue
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 54)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		var name_lbl := Label.new()
		name_lbl.text = state.item_name(kind)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_override("font", _f_row_med_36)
		name_lbl.add_theme_font_size_override("font_size", 36)
		name_lbl.add_theme_color_override("font_color", TEXT_INK if offer.remaining > 0 else TEXT_DIM)
		row.add_child(name_lbl)

		var price_text := "%s度" % energy_text(offer.price) if offer.remaining > 0 else exhausted
		if side == "demand" and kind == "aaa" and offer.remaining > 0:
			var empty: Dictionary = state.market_offer(side, kind, location, 0)
			price_text = "%s-%s度" % [energy_text(empty.price), energy_text(offer.price)]
		var price_lbl := Label.new()
		price_lbl.text = price_text
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		price_lbl.mouse_filter = MOUSE_FILTER_IGNORE
		price_lbl.add_theme_font_override("font", _f_row_med_36)
		price_lbl.add_theme_font_size_override("font_size", 36)
		price_lbl.add_theme_color_override("font_color", TEXT_INK if offer.remaining > 0 else TEXT_DIM)
		row.add_child(price_lbl)
		var gutter := Control.new()
		gutter.custom_minimum_size.x = 28
		gutter.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(gutter)
		container.add_child(row)


func _add_empty_row(container: VBoxContainer, message: String) -> void:
	var lbl := Label.new()
	lbl.text = message
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _f_row_med_36)
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", TEXT_DIM)
	container.add_child(lbl)


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func select_station(station: String) -> void:
	selected_station = station
	SoundEvents.play("map_station_select")
	if is_instance_valid(rail_map) and screen == "map":
		rail_map.set_selected(station, true)
		refresh_station_details()
		_sync_connector()
	else:
		show_map()


func travel() -> void:
	if is_instance_valid(emergency_panel): return
	var steps := Rail.route(state.station, selected_station).size() - 1
	if state.travel_to(selected_station, steps):
		SoundEvents.play("train_travel")
		exit("已抵达 %s · 消耗车内电源 %d 度" % [state.station, steps * state.travel_cost_per_stop()])
	else:
		SoundEvents.play("ui_error")
