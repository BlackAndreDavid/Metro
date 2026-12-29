extends Control

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## PSD-faithful 3840x2160 bidirectional station shop & locker trade UI driven by shop_psd_layout.json.

const Markets = preload("res://scripts/cabin_markets.gd")
const ItemCatalog = preload("res://scripts/items/item_catalog.gd")
const DragItem = preload("res://scripts/commerce/shop_drag_item.gd")

const LAYOUT_PATH := "res://content/shop_psd_layout.json"
const TEX_DIR := "res://assets/textures/ui_shop/"
const HARD_LIGHT_SHADER := preload("res://assets/shaders/hard_light_box.gdshader")

const CELL_SIZE := 180
const LOCKER_COLS := 12
const LOCKER_ROWS := 3
const SHOP_ROWS := 2
const SHOP_DEFAULT_HEIGHT := 360

const COLOR_TITLE_LIGHT := Color("cccccc")
const COLOR_INK := Color("342743")
const COLOR_SELL_FILL := Color("41639c")
const COLOR_SELL_BORDER := Color("815450")
const COLOR_BUY_FILL := Color("90524f")
const COLOR_BUY_BORDER := Color("4e6399")
const COLOR_SHOP_BORDER := Color("9a9b9e")

var home: Control
var state: RefCounted
var _layout: Dictionary = {}

var _buy_queue: Array[String] = []
var _sell_queue: Array[int] = []
const Helper = preload("res://scripts/ui/psd_ui_helper.gd")
var _sell_source := "locker"
var _source_labels := {}
var _animating := false
var _last_status := ""

var _f_sec_med_48: FontVariation
var _f_locker_med_48: FontVariation
var _f_tray_bold_48: FontVariation
var _f_trade_bold_72: FontVariation
var _f_cap_med_36: FontVariation
var _f_demand_med_36: FontVariation
var _f_hud_med_36: FontVariation
var _f_face_eyes: FontVariation
var _f_face_mouth: FontVariation

var _buy_tray: Control
var _sell_tray: Control
var _buy_tray_origin := Vector2.ZERO
var _sell_tray_origin := Vector2.ZERO
var _bell_btn: TextureButton
var _shop_content: Control
var _shop_sel_layer: Control
var _shop_items_layer: Control
var _demand_list: VBoxContainer
var _locker_clip: Control
var _locker_scroll_y := 0.0
var _locker_panning := false
var _locker_pan_last_y := 0.0
var _locker_grid_bg: Control
var _locker_sel_layer: Control
var _locker_items_layer: Control
var _f_locker_v2_60: FontVariation
var _f_hint_24: FontVariation
var _locker_hover_caption: Label
var _account_label: Label
var _quote_label: Label
var _status_label: Label

var _grid_cell_tex: Texture2D
var _buy_sel_box: ColorRect
var _sell_sel_box: ColorRect


func _ready() -> void:
	_load_layout()
	_ensure_fonts()
	_grid_cell_tex = load(TEX_DIR + "grid_cell.png") as Texture2D

	var r := $ViewportContainer/Viewport/Root3840
	_buy_tray = r.get_node("TrayLayer/BuyTray")
	_sell_tray = r.get_node("TrayLayer/SellTray")
	_buy_tray_origin = _buy_tray.position
	_sell_tray_origin = _sell_tray.position
	_buy_tray.controller = self
	_buy_tray.expected_source = "shop"
	_sell_tray.controller = self
	_sell_tray.expected_source = "locker"

	_bell_btn = r.get_node("TradeBellGroup/BellBtn") as TextureButton
	preload("res://scripts/ui/juicy_button_fx.gd").bind(_bell_btn, [_bell_btn], 6.0, 1.07, 1.14)
	_bell_btn.pressed.connect(execute_trade)

	_shop_content = r.get_node("ShopScroll/ShopContent")
	_shop_sel_layer = _shop_content.get_node("ShopSelectionLayer")
	_shop_items_layer = _shop_content.get_node("ShopItemsLayer")
	_demand_list = r.get_node("DemandScroll/DemandList") as VBoxContainer
	_locker_clip = r.get_node("LockerClip")
	_locker_grid_bg = _locker_clip.get_node("LockerGridBg")
	_locker_sel_layer = _locker_clip.get_node("LockerSelectionLayer")
	_locker_items_layer = _locker_clip.get_node("LockerItemsLayer")
	_locker_clip.gui_input.connect(_on_locker_pan_input)
	_locker_hover_caption = r.get_node("LockerHoverCaption") as Label
	_account_label = r.get_node("HudBar/AccountLabel") as Label
	_quote_label = r.get_node("HudBar/QuoteLabel") as Label
	_status_label = r.get_node("HudBar/StatusLabel") as Label

	_apply_fonts(r)
	_build_locker_badges(r)
	_build_selection_boxes()

	var ret_btn := r.get_node("ReturnBtn") as TextureButton
	preload("res://scripts/ui/juicy_button_fx.gd").bind(ret_btn, [ret_btn], 6.0, 1.06, 1.14)
	ret_btn.pressed.connect(func():
		if _animating:
			return
		if home != null and home.has_method("show_cabin"):
			# Finish dispatching the click before removing this SubViewport.
			home.call_deferred("show_cabin")
	)

	var da := r.get_node("DarkAngle") as TextureRect
	var da_ops: Array = _layout.get("dark_angle_opacities", [0.6, 0.6])
	if da.material is ShaderMaterial and da_ops.size() >= 2:
		(da.material as ShaderMaterial).set_shader_parameter("opacity_a", float(da_ops[0]))
		(da.material as ShaderMaterial).set_shader_parameter("opacity_b", float(da_ops[1]))

	var glass := r.get_node("GlassOverlay") as TextureRect
	if glass.material is ShaderMaterial:
		(glass.material as ShaderMaterial).set_shader_parameter("opacity", float(_layout.get("glass_opacity", 0.6)))


func refresh_item_sheet() -> void:
	if not _animating: refresh()

func configure(owner_home: Control) -> void:
	add_to_group("item_sheet_views")
	home = owner_home
	state = owner_home.state
	if not is_node_ready():
		await ready
	if home != null:
		home.status = _status_label
	_build_locker_grid_bg()
	refresh("")


func is_animating() -> bool:
	return _animating


func can_drag_payload(payload: Dictionary) -> bool:
	var src := str(payload.get("source", ""))
	if src == "shop":
		var kind := str(payload.get("kind", ""))
		var offer: Dictionary = state.market_offer("stock", kind)
		return not offer.is_empty() and _available_stock_after_queue(kind) > 0
	if src in ["locker", "bag"]:
		var id := int(payload.get("id", -1))
		if id in _sell_queue:
			return false
		var entry: Dictionary = state.trade_item(id)
		if entry.is_empty():
			return false
		var offer: Dictionary = state.market_offer("demand", entry.kind, state.station, int(entry.get("charge", state.FULL_CHARGE)))
		return not offer.is_empty() and _available_demand_after_queue(entry.kind) > 0
	return false


func set_status(message: String) -> void:
	_last_status = message
	if _status_label != null:
		_status_label.text = message


func _load_layout() -> void:
	if not FileAccess.file_exists(LAYOUT_PATH):
		return
	var text := FileAccess.get_file_as_string(LAYOUT_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_layout = parsed


func _make_font(path: String, size_px: int, tracking_em_1000: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(path) as Font
	fv.spacing_glyph = roundi(float(size_px) * float(tracking_em_1000) / 1000.0)
	return fv


func _ensure_fonts() -> void:
	if _f_sec_med_48 != null:
		return
	const BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
	const MED := "res://assets/fonts/NotoSansSC-Medium.ttf"
	_f_sec_med_48 = _make_font(MED, 48, 25)
	_f_locker_med_48 = _make_font(MED, 48, 100)
	_f_tray_bold_48 = _make_font(BOLD, 48, 25)
	_f_trade_bold_72 = _make_font(BOLD, 72, 100)
	_f_cap_med_36 = _make_font(MED, 36, 25)
	_f_demand_med_36 = _make_font(MED, 36, 100)
	_f_hud_med_36 = _make_font(MED, 36, 25)
	_f_face_eyes = _make_font(MED, 18, 25)
	_f_face_mouth = _make_font(MED, 30, 25)
	_f_locker_v2_60 = _make_font(MED, 60, 100)
	_f_hint_24 = _make_font(MED, 24, 100)


func _apply_fonts(r: Node) -> void:
	_set_lbl_font(r.get_node("Nameboxes/NameboxShop/ShopTitle"), _f_sec_med_48, 48)
	_set_lbl_font(r.get_node("Nameboxes/NameboxDemand/DemandTitle"), _f_sec_med_48, 48)
	_set_lbl_font(r.get_node("Nameboxes/LockerTitle"), _f_locker_v2_60, 60)
	_set_lbl_font(r.get_node("ReturnBtn/ReturnLabel"), _f_sec_med_48, 48)
	_set_lbl_font(r.get_node("Nameboxes/NameboxDemand/DemandCircle/FaceEyes"), _f_face_eyes, 18)
	_set_lbl_font(r.get_node("Nameboxes/NameboxDemand/DemandCircle/FaceMouth"), _f_face_mouth, 30)

	_set_lbl_font(_buy_tray.get_node("TrayLabelLeft"), _f_tray_bold_48, 48)
	_set_lbl_font(_buy_tray.get_node("TrayLabelRight"), _f_tray_bold_48, 48)
	_set_lbl_font(_sell_tray.get_node("TrayLabelLeft"), _f_tray_bold_48, 48)
	_set_lbl_font(_sell_tray.get_node("TrayLabelRight"), _f_tray_bold_48, 48)

	_set_lbl_font(r.get_node("TradeBellGroup/TradeLabelShadow"), _f_trade_bold_72, 72)
	_set_lbl_font(r.get_node("TradeBellGroup/TradeLabel"), _f_trade_bold_72, 72)

	_set_lbl_font(_locker_hover_caption, _f_cap_med_36, 36)
	_set_lbl_font(_account_label, _f_hud_med_36, 34)
	_set_lbl_font(_quote_label, _f_hud_med_36, 34)
	_set_lbl_font(_status_label, _f_hud_med_36, 34)


func _set_lbl_font(node: Node, fv: FontVariation, sz: int) -> void:
	if node is Label:
		(node as Label).add_theme_font_override("font", fv)
		(node as Label).add_theme_font_size_override("font_size", sz)


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _energy_str(amount: float) -> String:
	if home != null and home.has_method("energy_text"):
		return home.energy_text(amount)
	var rounded := snappedf(amount, 0.1)
	return str(roundi(rounded)) if is_equal_approx(rounded, roundf(rounded)) else str(rounded)


func _build_locker_badges(r: Node) -> void:
	var rects: Dictionary = _layout.get("rects", {})
	var nameboxes := r.get_node("Nameboxes")
	if rects.has("locker_name_badge") and ResourceLoader.exists(TEX_DIR + "locker_name_badge.png"):
		var lr: Array = rects["locker_name_badge"]
		var nb := TextureRect.new()
		nb.name = "LockerNameBadgeV2"
		nb.texture = load(TEX_DIR + "locker_name_badge.png") as Texture2D
		nb.position = Vector2(float(lr[0]), float(lr[1]))
		nb.size = Vector2(float(lr[2]), float(lr[3]))
		nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nameboxes.add_child(nb)
		var title := nameboxes.get_node("LockerTitle") as Label
		nameboxes.move_child(nb, title.get_index())
		nb.position += Vector2(116, -68)
		title.position += Vector2(116, -68)
		var bag := nb.duplicate() as TextureRect
		bag.name = "BagBadge"
		bag.position.x += 355
		nameboxes.add_child(bag)
		var bag_title := title.duplicate() as Label
		bag_title.name = "BagTitle"
		bag_title.position.x += 355
		bag_title.text = "背包"
		nameboxes.add_child(bag_title)
		_source_labels = {"locker":title, "bag":bag_title}
		bag_title.self_modulate.a = 0.55
		Helper.make_invisible_btn(nameboxes, "LockerTab", nb.get_rect(), _select_sale_source.bind("locker"), [nb, title])
		Helper.make_invisible_btn(nameboxes, "BagTab", bag.get_rect(), _select_sale_source.bind("bag"), [bag, bag_title])
	if rects.has("drag_hint_badge") and ResourceLoader.exists(TEX_DIR + "drag_hint_badge.png"):
		var hr: Array = rects["drag_hint_badge"]
		var hb := TextureRect.new()
		hb.name = "DragHintBadge"
		hb.texture = load(TEX_DIR + "drag_hint_badge.png") as Texture2D
		hb.position = Vector2(float(hr[0]), float(hr[1]))
		hb.size = Vector2(float(hr[2]), float(hr[3]))
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nameboxes.add_child(hb)
		var hl := Label.new()
		hl.name = "DragHintLabel"
		hl.text = "可自由拖动查看完整范围"
		hl.position = hb.position
		hl.size = hb.size
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hl.add_theme_font_override("font", _f_hint_24)
		hl.add_theme_font_size_override("font_size", 24)
		hl.add_theme_color_override("font_color", Color.WHITE)
		nameboxes.add_child(hl)


func _select_sale_source(source: String) -> void:
	if _animating or source == _sell_source: return
	_sell_source = source
	for key in _source_labels:
		_source_labels[key].self_modulate.a = 1.0 if source == key else 0.55
	_set_locker_scroll(0.0)
	_build_locker_grid_bg()
	refresh()

func _build_locker_grid_bg() -> void:
	_clear(_locker_grid_bg)
	var rows: int = state.grid_size(_sell_source).y if state != null else LOCKER_ROWS
	var cols: int = state.grid_size(_sell_source).x if state != null else LOCKER_COLS
	_locker_grid_bg.size = Vector2(cols * CELL_SIZE, rows * CELL_SIZE)
	_locker_sel_layer.size = _locker_grid_bg.size
	_locker_items_layer.size = _locker_grid_bg.size
	for layer in [_locker_grid_bg, _locker_sel_layer, _locker_items_layer]:
		layer.position.x = maxf(0.0, (_locker_clip.size.x - cols * CELL_SIZE) * 0.5)
	for row in range(rows):
		for col in range(cols):
			var cell := TextureRect.new()
			cell.texture = _grid_cell_tex
			cell.position = Vector2(col * CELL_SIZE, row * CELL_SIZE)
			cell.size = Vector2(CELL_SIZE, CELL_SIZE)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_locker_grid_bg.add_child(cell)


func _set_locker_scroll(y: float) -> void:
	var rows: int = state.grid_size(_sell_source).y if state != null else LOCKER_ROWS
	var max_y := maxf(0.0, float(rows * CELL_SIZE) - _locker_clip.size.y)
	_locker_scroll_y = clampf(y, 0.0, max_y)
	_locker_grid_bg.position.y = -_locker_scroll_y
	_locker_sel_layer.position.y = -_locker_scroll_y
	_locker_items_layer.position.y = -_locker_scroll_y


func _on_locker_pan_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var delta := Helper.locker_wheel_delta(event)
		if delta != 0.0:
			_set_locker_scroll(_locker_scroll_y + delta)
			_locker_clip.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_locker_panning = event.pressed
			_locker_pan_last_y = event.position.y
			_locker_clip.accept_event()
	elif event is InputEventMouseMotion and _locker_panning:
		var dy: float = event.position.y - _locker_pan_last_y
		_locker_pan_last_y = event.position.y
		_set_locker_scroll(_locker_scroll_y - dy)
		_locker_clip.accept_event()


func _make_selection_box(fill: Color, border: Color) -> ColorRect:
	var box := ColorRect.new()
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = HARD_LIGHT_SHADER
	mat.set_shader_parameter("fill_color", fill)
	mat.set_shader_parameter("border_color", border)
	mat.set_shader_parameter("fill_opacity", 0.8)
	mat.set_shader_parameter("border_px", 5.0)
	box.material = mat
	return box


func _build_selection_boxes() -> void:
	_buy_sel_box = _make_selection_box(COLOR_BUY_FILL, COLOR_BUY_BORDER)
	_buy_sel_box.name = "BuySelectionBox"
	_shop_sel_layer.add_child(_buy_sel_box)

	_sell_sel_box = _make_selection_box(COLOR_SELL_FILL, COLOR_SELL_BORDER)
	_sell_sel_box.name = "SellSelectionBox"
	_locker_sel_layer.add_child(_sell_sel_box)


func _update_selection_box(box: ColorRect, pos: Vector2, sz: Vector2) -> void:
	box.position = pos
	box.size = sz
	if box.material is ShaderMaterial:
		(box.material as ShaderMaterial).set_shader_parameter("box_size", sz)
	box.visible = true


func on_item_hover(card: Control, entered: bool) -> void:
	if card.is_buy_side:
		if entered and card.selectable and not _animating:
			_update_selection_box(_buy_sel_box, card.position - Vector2(3, 3), card.size + Vector2(6, 6))
		else:
			_buy_sel_box.visible = false
	else:
		if entered and card.selectable and not _animating:
			_update_selection_box(_sell_sel_box, card.position - Vector2(3, 3), card.size + Vector2(6, 6))
			_locker_hover_caption.text = "%s - %s度" % [card.item_name_text, card.price_text]
			var cap_w := maxf(card.size.x + 120.0, 320.0)
			var gx := 840.0 + _locker_items_layer.position.x + card.position.x + card.size.x * 0.5 - cap_w * 0.5
			var vis_y := card.position.y - _locker_scroll_y
			var gy := 1440.0 + vis_y - 52.0 if vis_y >= 60.0 else 1440.0 + vis_y + 4.0
			_locker_hover_caption.position = Vector2(clampf(gx, 820.0, 3020.0 - cap_w), gy)
			_locker_hover_caption.size = Vector2(cap_w, 48.0)
			_locker_hover_caption.visible = true
		else:
			_sell_sel_box.visible = false
			_locker_hover_caption.visible = false


func _item_texture(kind: String) -> Texture2D:
	if state != null and state.ITEM_DEFINITIONS.has(kind):
		return state.ITEM_DEFINITIONS[kind].texture
	return null


func _available_stock_after_queue(kind: String) -> int:
	var offer: Dictionary = state.market_offer("stock", kind)
	if offer.is_empty():
		return 0
	var queued := 0
	for k in _buy_queue:
		if k == kind:
			queued += 1
	return maxi(0, int(offer.remaining) - queued)


func _available_demand_after_queue(kind: String) -> int:
	var offer: Dictionary = state.market_offer("demand", kind)
	if offer.is_empty():
		return 0
	var queued := 0
	for id in _sell_queue:
		var e: Dictionary = state.trade_item(id)
		if not e.is_empty() and e.kind == kind:
			queued += 1
	return maxi(0, int(offer.remaining) - queued)


func refresh(message: String = "") -> void:
	if state == null:
		return
	_buy_sel_box.visible = false
	_sell_sel_box.visible = false
	_locker_hover_caption.visible = false

	# Prune stale queued IDs (e.g. if locker changed externally)
	var valid_sell: Array[int] = []
	for id in _sell_queue:
		if not state.trade_item(id).is_empty():
			valid_sell.append(id)
	_sell_queue = valid_sell

	var market: Dictionary = Markets.profile(state.station)
	var debt_part := ("  ·  欠费 %s 度" % _energy_str(state.debt)) if state.debt > 0.0 else ""
	_account_label.text = "%s  ·  账户 %s 度%s" % [market.name, _energy_str(state.account), debt_part]

	_render_shop_shelf()
	_render_demand_list()
	_render_locker_items()
	_render_tray_items()
	_update_quote(message)


func _collect_shop_kinds() -> Array[String]:
	var seen := {}
	var kinds: Array[String] = []
	var profile: Dictionary = Markets.profile(state.station)
	for raw_k in Markets.ESSENTIALS.keys():
		var k := ItemCatalog.runtime_id(str(raw_k))
		if not seen.has(k):
			seen[k] = true
			kinds.append(k)
	for raw_k in profile.get("stock", {}).keys():
		var k := ItemCatalog.runtime_id(str(raw_k))
		if not seen.has(k):
			seen[k] = true
			kinds.append(k)
	return kinds


func _render_shop_shelf() -> void:
	# Clear dynamic cells & items while preserving selection box node
	for child in _shop_sel_layer.get_children():
		if child != _buy_sel_box:
			_shop_sel_layer.remove_child(child)
			child.queue_free()
	_clear(_shop_items_layer)

	var kinds := _collect_shop_kinds()
	var groups: Array[Dictionary] = []
	var total_cells_w := 0

	# Pack items left-to-right with generous breathing room so captions never collide
	var cursor_x := 0
	var gap := 78
	var idx := 0
	while idx < kinds.size():
		var kind: String = kinds[idx]
		var offer: Dictionary = state.market_offer("stock", kind)
		if offer.is_empty():
			idx += 1
			continue
		var fp: Vector2i = state.footprint(kind, false)
		var rot := false
		if fp.y > SHOP_ROWS and fp.x <= SHOP_ROWS:
			fp = Vector2i(fp.y, fp.x)
			rot = true
		var span := Vector2i(clampi(fp.x, 1, 4), clampi(fp.y, 1, SHOP_ROWS))
		var remaining_now := _available_stock_after_queue(kind)
		var rect_pos := Vector2(cursor_x, 15.0)
		var rect_sz := Vector2(span.x * CELL_SIZE, span.y * CELL_SIZE)
		groups.append({
			"kind": kind,
			"offer": offer,
			"remaining": remaining_now,
			"span": span,
			"rot": rot,
			"pos": rect_pos,
			"size": rect_sz,
		})
		cursor_x += int(rect_sz.x) + gap
		idx += 1

	total_cells_w = maxi(2410, cursor_x - gap + 120)
	_shop_content.custom_minimum_size = Vector2(total_cells_w, 446)
	_shop_content.size = Vector2(total_cells_w, 446)
	_shop_sel_layer.size = _shop_content.size
	_shop_items_layer.size = _shop_content.size

	# Center horizontally inside 2410px shelf when items fit
	var used_w := maxf(0.0, float(cursor_x - gap))
	var start_offset_x := maxf(48.0, (2410.0 - used_w) * 0.5) if used_w <= 2314.0 else 48.0

	for g in groups:
		var pos := Vector2(start_offset_x + float(g.pos.x), float(g.pos.y))
		var sz: Vector2 = g.size
		var span: Vector2i = g.span
		var kind: String = g.kind
		var price_val := float(g.offer.price)
		var rem := int(g.remaining)

		# Bordered cell frame (matches PSD shop-goods 6px #9a9b9e stroke)
		var frame := Panel.new()
		frame.position = pos - Vector2(6, 6)
		frame.size = sz + Vector2(12, 12)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.55, 0.56, 0.58, 0.0)
		sb.border_color = COLOR_SHOP_BORDER
		sb.set_border_width_all(6)
		frame.add_theme_stylebox_override("panel", sb)
		_shop_sel_layer.add_child(frame)

		# Individual 180x180 grid cells
		for cy in range(span.y):
			for cx in range(span.x):
				var cell := TextureRect.new()
				cell.texture = _grid_cell_tex
				cell.position = pos + Vector2(cx * CELL_SIZE, cy * CELL_SIZE)
				cell.size = Vector2(CELL_SIZE, CELL_SIZE)
				cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_shop_sel_layer.add_child(cell)

		# Keep buy selection box rendered right above grid cells, below item sprite
		_shop_sel_layer.move_child(_buy_sel_box, _shop_sel_layer.get_child_count() - 1)

		var card := DragItem.new()
		card.name = "Shop_" + kind
		card.controller = self
		card.payload = {"source": "shop", "kind": kind}
		card.item_texture = _item_texture(kind)
		card.item_name_text = state.item_name(kind)
		card.price_text = _energy_str(price_val)
		card.cell_span = span
		card.rotated = bool(g.rot)
		card.is_buy_side = true
		card.selectable = rem > 0
		card.position = pos
		card.size = sz
		card.tooltip_text = "%s · %s度 · 剩余 %d 件（拖入左盘买入）" % [card.item_name_text, card.price_text, rem]
		card.tooltip_text += "\n" + state.item_hint(kind)
		preload("res://scripts/ui/psd_ui_helper.gd").rarity_plate(card, Rect2(Vector2.ZERO, sz), state.rarity_color(kind), 1.0 if rem > 0 else 0.35)
		_shop_items_layer.add_child(card)

		if card.item_texture != null:
			var sp := Helper.make_item_sprite(kind, card.item_texture, sz - Vector2(20, 20), card.rotated, false, 1.0 if rem > 0 else 0.35)
			sp.position += Vector2(10, 10)
			card.add_child(sp)

		# Caption directly underneath the item: "商品名 - X度" (auto-fit font down to 26px if narrow)
		var cap := Label.new()
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.text = "%s - %s度" % [card.item_name_text, card.price_text]
		if rem == 0:
			cap.text = "%s - 售罄" % card.item_name_text
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var cap_w := sz.x + 68.0
		var cap_fs := 36
		while cap_fs > 24 and _f_cap_med_36.get_string_size(cap.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cap_fs).x > cap_w - 8.0:
			cap_fs -= 2
		cap.position = Vector2(pos.x + sz.x * 0.5 - cap_w * 0.5, pos.y + sz.y + 10.0)
		cap.size = Vector2(cap_w, 46.0)
		cap.add_theme_font_override("font", _f_cap_med_36)
		cap.add_theme_font_size_override("font_size", cap_fs)
		cap.add_theme_color_override("font_color", Color.WHITE if rem > 0 else Color(0.82, 0.82, 0.82, 0.7))
		cap.add_theme_color_override("font_outline_color", Color(0.10, 0.09, 0.14, 0.90))
		cap.add_theme_constant_override("outline_size", 6)
		_shop_items_layer.add_child(cap)


# Station services share the existing demand area, never the purchase/sale queues.
const Recovery = preload("res://scripts/core/medicine_recovery.gd")

func _station_button(row: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 70
	button.add_theme_font_override("font", _f_demand_med_36)
	button.add_theme_font_size_override("font_size", 36)
	for mode in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = COLOR_BUY_FILL if mode == "normal" else COLOR_INK
		button.add_theme_stylebox_override(mode, style)
	button.pressed.connect(action)
	row.add_child(button)

func _station_actions(confirm := false) -> void:
	if state.trip_active or state.has_story(Recovery.DONE): return
	var clinic: bool = state.station == Recovery.CLINIC and state.has_story("meeting")
	var held := Recovery.held_at(state)
	if clinic and Recovery.released(state):
		if confirm and Recovery.can_deliver(state):
			var row := HBoxContainer.new()
			_demand_list.add_child(row)
			_station_button(row, "确认交付", func(): refresh(Recovery.deliver(state)))
			_station_button(row, "取消", func(): refresh())
		else:
			_station_button(_demand_list, "交给医生 · 氯巴占片", _ask_delivery)
		return
	if clinic and Recovery.issue_pending(state):
		_station_button(_demand_list, "领取药品回收凭证", func(): refresh(Recovery.reissue(state)))
	elif clinic:
		var cert := Recovery.locate(state, Recovery.permit())
		if not cert.is_empty() and state.is_base_container(cert.container):
			_station_button(_demand_list, "查看药品回收凭证", func(): set_status(Recovery.reissue(state)))
	if held == state.station:
		_station_button(_demand_list, "凭证领取暂存药品", _claim_medicine)
	elif not held.is_empty() and clinic:
		_station_button(_demand_list, "查看暂存记录", func(): set_status("氯巴占片暂存在【%s】，请携证到该站领取。" % Recovery.station_label(held)))

func _claim_medicine() -> void:
	if home != null and home.story and home.story.enabled:
		home.story.claim_medicine.call_deferred()
	else:
		refresh(Recovery.claim(state))

func _ask_delivery() -> void:
	if not Recovery.can_deliver(state):
		set_status("请先将已放行的氯巴占片从车厢仓储移到背包或口袋。")
		return
	if home != null and home.story and home.story.enabled:
		home.story.start_delivery.call_deferred()
		return
	_render_demand_list(true)
	set_status("将一盒氯巴占片交给抚顺路医生？")

func _render_demand_list(confirm := false) -> void:
	_clear(_demand_list)
	_station_actions(confirm)
	var demand: Dictionary = Markets.demand(state.station)
	for raw_k in demand.keys():
		var kind := ItemCatalog.runtime_id(str(raw_k))
		var offer: Dictionary = state.market_offer("demand", kind)
		if offer.is_empty():
			continue
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 56)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var name_lbl := Label.new()
		name_lbl.text = state.item_name(kind)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_override("font", _f_demand_med_36)
		name_lbl.add_theme_font_size_override("font_size", 36)
		var rem := _available_demand_after_queue(kind)
		name_lbl.add_theme_color_override("font_color", COLOR_INK if rem > 0 else Color(COLOR_INK, 0.42))
		row.add_child(name_lbl)

		var price_lbl := Label.new()
		price_lbl.text = ("%s度" % _energy_str(float(offer.price))) if rem > 0 else "已满"
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price_lbl.add_theme_font_override("font", _f_demand_med_36)
		price_lbl.add_theme_font_size_override("font_size", 36)
		price_lbl.add_theme_color_override("font_color", COLOR_INK if rem > 0 else Color(COLOR_INK, 0.42))
		row.add_child(price_lbl)
		var gutter := Control.new()
		gutter.custom_minimum_size.x = 26
		gutter.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(gutter)

		_demand_list.add_child(row)


func _build_display_locker_placements() -> Array[Dictionary]:
	# Preserve cell coordinates when switching the source of a sale.
	var results: Array[Dictionary] = []
	for entry in state.entries(_sell_source):
		var fp: Vector2i = state.footprint(entry.kind, bool(entry.get("rotated", false)))
		results.append({
			"entry": entry,
			"x": int(entry.get("x", 0)),
			"y": int(entry.get("y", 0)),
			"span": fp,
			"rotated": bool(entry.get("rotated", false)),
		})
	return results


func _rect_free(occupied: Dictionary, x: int, y: int, fp: Vector2i) -> bool:
	for dy in range(fp.y):
		for dx in range(fp.x):
			if occupied.has(Vector2i(x + dx, y + dy)):
				return false
	return true


func _mark_rect(occupied: Dictionary, x: int, y: int, fp: Vector2i) -> void:
	for dy in range(fp.y):
		for dx in range(fp.x):
			occupied[Vector2i(x + dx, y + dy)] = true


func _render_locker_items() -> void:
	_clear(_locker_items_layer)
	var placements := _build_display_locker_placements()
	for p in placements:
		var entry: Dictionary = p.entry
		var id := int(entry.id)
		var kind := str(entry.kind)
		var span: Vector2i = p.span
		var offer: Dictionary = state.market_offer("demand", kind, state.station, int(entry.get("charge", state.FULL_CHARGE)))
		var queued := id in _sell_queue
		var sellable := (not offer.is_empty()) and (not queued) and (_available_demand_after_queue(kind) > 0)

		var pos := Vector2(int(p.x) * CELL_SIZE, int(p.y) * CELL_SIZE)
		var sz := Vector2(span.x * CELL_SIZE, span.y * CELL_SIZE)

		var card := DragItem.new()
		card.name = "Locker_" + str(id)
		card.controller = self
		card.payload = {"source": _sell_source, "id": id, "kind": kind}
		card.item_texture = _item_texture(kind)
		card.item_name_text = state.item_name(kind)
		card.price_text = _energy_str(float(offer.price)) if not offer.is_empty() else "不收购"
		card.cell_span = span
		card.rotated = bool(p.rotated)
		card.mirrored = bool(entry.get("mirrored", false))
		card.is_buy_side = false
		card.selectable = sellable
		card.position = pos
		card.size = sz
		if queued:
			card.tooltip_text = "%s（已在卖出盘中）" % card.item_name_text
		elif not offer.is_empty():
			card.tooltip_text = "%s · 收购价 %s度（拖入右盘卖出）" % [card.item_name_text, card.price_text]
		else:
			card.tooltip_text = "%s（本站不收购）" % card.item_name_text
		card.tooltip_text += "\n" + state.item_hint(kind)
		preload("res://scripts/ui/psd_ui_helper.gd").rarity_plate(card, Rect2(Vector2.ZERO, sz), state.rarity_color(kind), 0.28 if queued else (1.0 if sellable else 0.45))
		_locker_items_layer.add_child(card)

		if card.item_texture != null:
			var alpha := 0.28 if queued else (1.0 if sellable else 0.45)
			var sp := Helper.make_item_sprite(kind, card.item_texture, sz - Vector2(20, 20), card.rotated, card.mirrored, alpha)
			sp.position += Vector2(10, 10)
			card.add_child(sp)


func _render_tray_items() -> void:
	var buy_box := _buy_tray.get_node("QueuedItems")
	var sell_box := _sell_tray.get_node("QueuedItems")
	_clear(buy_box)
	_clear(sell_box)

	for i in range(_buy_queue.size()):
		var kind: String = _buy_queue[i]
		_add_tray_chip(buy_box, "BuyChip_%d" % i, kind, i, true)

	for i in range(_sell_queue.size()):
		var id: int = _sell_queue[i]
		var entry: Dictionary = state.trade_item(id)
		if entry.is_empty():
			continue
		_add_tray_chip(sell_box, "SellChip_%d" % i, str(entry.kind), i, false)


func _add_tray_chip(parent: Control, node_name: String, kind: String, idx: int, is_buy: bool) -> void:
	var col := idx % 4
	var row := idx / 4
	var chip := Button.new()
	chip.name = node_name
	chip.flat = true
	chip.focus_mode = Control.FOCUS_NONE
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.position = Vector2(col * 138.0, row * 126.0)
	chip.size = Vector2(128.0, 118.0)
	chip.tooltip_text = "点击撤回%s" % state.item_name(kind)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(state.rarity_color(kind), 0.28)
	sb.border_color = state.rarity_color(kind)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	chip.add_theme_stylebox_override("normal", sb)
	chip.add_theme_stylebox_override("hover", sb)
	chip.add_theme_stylebox_override("pressed", sb)
	chip.pressed.connect(func():
		if _animating:
			return
		if is_buy:
			remove_buy(idx)
		else:
			remove_sell(idx)
	)
	var tex := _item_texture(kind)
	if tex != null:
		var tr := Helper.make_item_sprite(kind, tex, Vector2(96, 86))
		tr.position = Vector2(16, 8)
		chip.add_child(tr)
	var lbl := Label.new()
	lbl.text = state.item_name(kind)
	lbl.position = Vector2(2, 86)
	lbl.size = Vector2(124, 30)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _f_hint_24)
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	chip.add_child(lbl)
	parent.add_child(chip)


func queue_buy(kind: String) -> void:
	if _animating or kind.is_empty():
		return
	var resolved := ItemCatalog.runtime_id(kind)
	if _available_stock_after_queue(resolved) <= 0:
		set_status("%s今日库存不足。" % state.item_name(resolved))
		SoundEvents.play("ui_error")
		return
	_buy_queue.append(resolved)
	SoundEvents.play("trade_tray_add")
	refresh("已将%s放入买入盘。" % state.item_name(resolved))


func remove_buy(index: int) -> void:
	if _animating or index < 0 or index >= _buy_queue.size():
		return
	var kind: String = _buy_queue[index]
	_buy_queue.remove_at(index)
	SoundEvents.play("trade_tray_remove")
	refresh("已撤回%s。" % state.item_name(kind))


func queue_sell(id: int) -> void:
	if _animating or id < 0:
		return
	if id in _sell_queue:
		return
	var entry: Dictionary = state.trade_item(id)
	if entry.is_empty():
		set_status("储物柜中找不到该物品。")
		SoundEvents.play("ui_error")
		return
	var offer: Dictionary = state.market_offer("demand", entry.kind, state.station, int(entry.get("charge", state.FULL_CHARGE)))
	if offer.is_empty():
		set_status("本站不收购%s。" % state.item_name(entry.kind))
		SoundEvents.play("ui_error")
		return
	if _available_demand_after_queue(entry.kind) <= 0:
		set_status("本站今日%s收购额度已满。" % state.item_name(entry.kind))
		SoundEvents.play("ui_error")
		return
	_sell_queue.append(id)
	SoundEvents.play("trade_tray_add")
	refresh("已将%s放入卖出盘。" % state.item_name(entry.kind))


func remove_sell(index: int) -> void:
	if _animating or index < 0 or index >= _sell_queue.size():
		return
	var id: int = _sell_queue[index]
	var entry: Dictionary = state.trade_item(id)
	_sell_queue.remove_at(index)
	SoundEvents.play("trade_tray_remove")
	refresh("已撤回%s。" % (state.item_name(entry.kind) if not entry.is_empty() else "物品"))


func _update_quote(message: String = "") -> void:
	if _buy_queue.is_empty() and _sell_queue.is_empty():
		_quote_label.text = "商品拖到红盘买入 · 储物柜或背包物品拖到蓝盘卖出 · 按铃成交"
		set_status(message)
		return
	var quote: Dictionary = state.preview_container_trade(_buy_queue, _sell_queue, "locker")
	var txt := "买入 %d 件（-%s度）  ·  卖出 %d 件（+%s度）  ·  净变动 %s%s度" % [
		_buy_queue.size(), _energy_str(float(quote.buy_total)),
		_sell_queue.size(), _energy_str(float(quote.sell_total)),
		"+" if float(quote.net_delta) > 0.0 else "",
		_energy_str(float(quote.net_delta)),
	]
	if float(quote.shortfall) > 0.0:
		txt += "  （需赊购 %s 度）" % _energy_str(float(quote.shortfall))
	_quote_label.text = txt
	if not message.is_empty():
		set_status(message)
	elif not quote.problem.is_empty():
		set_status(str(quote.problem))
	else:
		set_status("点击中央铃铛完成交易")


func execute_trade() -> void:
	if _animating:
		return
	var quote: Dictionary = state.preview_container_trade(_buy_queue, _sell_queue, "locker")
	if not quote.problem.is_empty():
		set_status(str(quote.problem))
		SoundEvents.play("trade_fail")
		var shake := create_tween()
		shake.tween_property(_bell_btn, "scale", Vector2(0.94, 0.94), 0.06)
		shake.tween_property(_bell_btn, "scale", Vector2.ONE, 0.08)
		return

	_animating = true
	SoundEvents.play("trade_bell")
	_bell_btn.disabled = true
	_buy_sel_box.visible = false
	_sell_sel_box.visible = false
	_locker_hover_caption.visible = false

	# Phase 1: push trays (buy tray down toward player, sell tray up toward shop)
	var bell_tw := create_tween()
	bell_tw.tween_property(_bell_btn, "scale", Vector2(0.93, 0.93), 0.10)
	bell_tw.tween_property(_bell_btn, "scale", Vector2.ONE, 0.14)

	var push_tw := create_tween().set_parallel(true)
	SoundEvents.play("trade_tray_slide")
	push_tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	push_tw.tween_property(_buy_tray, "position:y", _buy_tray_origin.y + 185.0, 0.26)
	push_tw.tween_property(_sell_tray, "position:y", _sell_tray_origin.y - 185.0, 0.26)
	await push_tw.finished

	# Commit atomic container trade on state.locker
	var result: Dictionary = state.commit_container_trade(_buy_queue, _sell_queue, "locker")
	_buy_queue.clear()
	_sell_queue.clear()
	_render_tray_items()

	# Phase 2: return trays smoothly to center origin
	var ret_tw := create_tween().set_parallel(true)
	SoundEvents.play("trade_tray_slide")
	ret_tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	ret_tw.tween_property(_buy_tray, "position:y", _buy_tray_origin.y, 0.24)
	ret_tw.tween_property(_sell_tray, "position:y", _sell_tray_origin.y, 0.24)
	await ret_tw.finished
	SoundEvents.play("trade_complete" if str(result.get("problem", "")).is_empty() else "trade_fail")

	_bell_btn.disabled = false
	_animating = false
	var summary := "交易完成！"
	if float(result.sell_total) > 0.0:
		summary += " 卖出 +%s度" % _energy_str(float(result.sell_total))
	if float(result.buy_total) > 0.0:
		summary += " 买入 -%s度" % _energy_str(float(result.buy_total))
	if float(result.get("added_debt", 0.0)) > 0.0:
		summary += "（欠费 +%s度）" % _energy_str(float(result.added_debt))
	refresh(summary)
