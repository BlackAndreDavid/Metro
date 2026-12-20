extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent real_scene_hud_fin.psd overlay placed above the live exploration scene.
## Preserves exact PSD font sizes, trackings, colors, and positions:
##   剩余时间：MM:SS  Bold 48 / 100  #ff9400
##   体力              Medium 36 / 100  #080e15
##   背包              Medium 36 / 100  #cccccc
##   B / Esc           Medium 24 / 100  #ffffff

const TEX_DIR := "res://assets/textures/ui_hud/"
const LAYOUT_PATH := "res://content/hud_psd_layout.json"

var _time_lbl: Label
var _stamina_fill: ColorRect
var _bag_items_layer: Control
var _bag_cell_size := 131
var _state: RefCounted
var _last_bag_sig := ""
var _on_bag_toggle: Callable
var _on_pause: Callable

func set_pause_visible(shown: bool) -> void:
	for item in ["PauseIcon", "PauseKeyBg", "PauseKeyLbl", "PauseBtn"]:
		find_child(item, true, false).visible = shown

func configure(state: RefCounted, on_bag_toggle: Callable, on_pause: Callable) -> void:
	add_to_group("item_sheet_views")
	_state = state
	_on_bag_toggle = on_bag_toggle
	_on_pause = on_pause
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var layout := Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Top-left decorative HUD trim
	add_tex(r, "HudDeco", TEX_DIR + "hud_decoration.png", Helper.rect_from(layout.get("hud_decoration", [0, 0, 1224, 304])))

	# Countdown timer bezel + dynamic LED label (exact PSD Bold 48 / Tracking 100 #ff9400)
	var tr := Helper.rect_from(layout.get("timer_bg", [168, 110, 587, 140]))
	add_tex(r, "TimerBg", TEX_DIR + "timer_bg.png", tr)
	var ttr := Helper.rect_from(layout.get("timer_text_rect", [243, 145, 419, 68]))
	_time_lbl = add_lbl(r, "TimeLbl", "剩余时间：01:30", Rect2(ttr.position.x, ttr.position.y, ttr.size.x, ttr.size.y), "Bold", 48.0, 100, Color("ff9400"), HORIZONTAL_ALIGNMENT_CENTER)

	# Stamina bar frame + fill + exact label "体力" (Medium 36 / Tracking 100 #080e15)
	var pfr := Helper.rect_from(layout.get("power_frame", [159, 232, 798, 104]))
	add_tex(r, "PowerFrame", TEX_DIR + "power_frame.png", pfr)
	var fill_origin := Vector2(185, 257)
	var fill_full_w := 733.0
	var fill_h := 40.0
	_stamina_fill = ColorRect.new()
	_stamina_fill.name = "StaminaFill"
	_stamina_fill.position = fill_origin
	_stamina_fill.size = Vector2(fill_full_w, fill_h)
	_stamina_fill.color = Color("8a4b3f")
	_stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_fill.set_meta("full_w", fill_full_w)
	r.add_child(_stamina_fill)
	add_lbl(r, "StaminaTitle", "体力", Rect2(953, 250, 110, 56), "Medium", 36.0, 100, Color("080e15"), HORIZONTAL_ALIGNMENT_LEFT)

	# Top-right minimap backing (live SurfaceMinimap sits aligned directly above this rect)
	add_tex(r, "MinimapBg", TEX_DIR + "minimap_bg.png", Helper.rect_from(layout.get("minimap_bg", [3151, 111, 517, 525])))

	# Top-right pause icon + Esc badge (Medium 24 / Tracking 100 #ffffff)
	var pr := Helper.rect_from(layout.get("pause_icon", [3661, 111, 77, 76]))
	add_tex(r, "PauseIcon", TEX_DIR + "pause_icon.png", pr)
	var pkr := Helper.rect_from(layout.get("pause_key_badge", [3654, 181, 93, 49]))
	add_tex(r, "PauseKeyBg", TEX_DIR + "key_badge.png", pkr)
	add_lbl(r, "PauseKeyLbl", "Esc", pkr, "Medium", 24.0, 100, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var pause_hit := Rect2(pr.position.x - 10, pr.position.y - 6, 106, 130)
	Helper.make_invisible_btn(r, "PauseBtn", pause_hit, func():
		if _on_pause.is_valid():
			_on_pause.call()
	)

	# Bottom-left bag preview widget (5x3 cells matching real_scene_hud_fin.psd)
	var br := Helper.rect_from(layout.get("hud_bag_bg", [162, 1531, 699, 477]))
	add_tex(r, "BagBg", TEX_DIR + "hud_bag_bg.png", br)
	var bbadge := Helper.rect_from(layout.get("hud_bag_badge", [411, 1501, 199, 74]))
	add_tex(r, "BagBadge", TEX_DIR + "hud_bag_badge.png", bbadge)
	add_lbl(r, "BagTitle", "背包", bbadge, "Medium", 36.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	var bkey := Helper.rect_from(layout.get("hud_bag_key_badge", [564, 1544, 93, 49]))
	add_tex(r, "BagKeyBg", TEX_DIR + "key_badge.png", bkey)
	add_lbl(r, "BagKeyLbl", "B", bkey, "Medium", 24.0, 100, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

	var origin: Array = layout.get("hud_bag_grid_origin", [182, 1593])
	_bag_cell_size = int(layout.get("hud_bag_cell_size", 131))
	var cell_tex := load(TEX_DIR + "hud_bag_cell.png") as Texture2D
	for y in range(3):
		for x in range(5):
			var c := TextureRect.new()
			c.texture = cell_tex
			c.position = Vector2(float(origin[0]) + x * _bag_cell_size, float(origin[1]) + y * _bag_cell_size)
			c.size = Vector2(_bag_cell_size, _bag_cell_size)
			c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			c.stretch_mode = TextureRect.STRETCH_SCALE
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.add_child(c)

	_bag_items_layer = Control.new()
	_bag_items_layer.name = "BagItems"
	_bag_items_layer.position = Vector2(float(origin[0]), float(origin[1]))
	_bag_items_layer.size = Vector2(5 * _bag_cell_size, 3 * _bag_cell_size)
	_bag_items_layer.clip_contents = true
	_bag_items_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_bag_items_layer)

	Helper.make_invisible_btn(r, "HudBagBtn", br, func():
		if _on_bag_toggle.is_valid():
			_on_bag_toggle.call()
	)
	refresh_bag_preview()


func update_countdown(remaining_ms: int, total_ms: int) -> void:
	if _time_lbl == null:
		return
	var secs := maxi(0, ceili(float(remaining_ms) / 1000.0))
	_time_lbl.text = "剩余时间：%02d:%02d" % [secs / 60, secs % 60]
	var ratio := float(remaining_ms) / maxi(1.0, float(total_ms))
	_time_lbl.add_theme_color_override("font_color", Color("ff6256") if ratio <= 0.15 else Color("ff9400"))


func update_time_caption(caption: String) -> void:
	if _time_lbl == null:
		return
	if caption.begins_with("地库"):
		_time_lbl.text = caption
		_time_lbl.add_theme_color_override("font_color", Color("82d9ad"))


func update_stamina(value: float, _running: bool, slowed: float, exhausted: bool) -> void:
	if _stamina_fill == null:
		return
	var full_w := float(_stamina_fill.get_meta("full_w", 742.0))
	_stamina_fill.size.x = full_w * clampf(value / 100.0, 0.0, 1.0)
	_stamina_fill.color = Color("b0473a") if slowed > 0.0 else Color("a8634f") if exhausted else Color("8a4b3f")


func refresh_item_sheet() -> void:
	_last_bag_sig = ""
	refresh_bag_preview()

func refresh_bag_preview() -> void:
	if _state == null or _bag_items_layer == null:
		return
	var entries: Array = _state.entries("bag")
	var sig := str(entries.size()) + ":"
	for e in entries:
		sig += "%d@%d,%d;" % [int(e.id), int(e.x), int(e.y)]
	if sig == _last_bag_sig:
		return
	_last_bag_sig = sig
	for ch in _bag_items_layer.get_children():
		_bag_items_layer.remove_child(ch)
		ch.queue_free()
	for entry in entries:
		var box: Rect2i = _state.item_rect(entry)
		if box.position.x >= 5 or box.position.y >= 3:
			continue
		var tex: Texture2D = _state.ITEM_DEFINITIONS[entry.kind].texture if _state.ITEM_DEFINITIONS.has(entry.kind) else null
		if tex == null:
			continue
		var card_sz := Vector2(box.size * _bag_cell_size)
		Helper.rarity_plate(_bag_items_layer, Rect2(Vector2(box.position * _bag_cell_size), card_sz), _state.rarity_color(entry.kind))
		var sp := Helper.make_outlined_sprite(tex, card_sz - Vector2(14, 14), bool(entry.get("rotated", false)), bool(entry.get("mirrored", false)), Color.WHITE, 2.5, 1.0)
		sp.position += Vector2(box.position * _bag_cell_size) + Vector2(7, 7)
		_bag_items_layer.add_child(sp)
