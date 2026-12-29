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
var _lamp_bar: Control
var _lamp_lbl: Label
var _lamp_fill: ColorRect
var _gear: Control
var _equipment_grid: BagGrid
var _battery_grid: BagGrid
var _state: RefCounted
var _bag: Control
var _background: TextureRect
var _bag_frame: Rect2
var _grid_offset: Vector2
var _nominal_cell: int
var _grid: BagGrid
var _on_pause: Callable

func set_pause_visible(shown: bool) -> void:
	for item in ["PauseIcon", "PauseKeyBg", "PauseKeyLbl", "PauseBtn"]:
		find_child(item, true, false).visible = shown

func configure(home: Control, on_bag_toggle: Callable, on_pause: Callable) -> void:
	add_to_group("item_sheet_views")
	_state = home.state
	_on_pause = on_pause
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var layout := Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Only a deliberate drop over the scene reaches this layer. Invalid inventory moves stay put.
	var ground := Control.new()
	ground.name = "GroundDrop"
	ground.size = r.size
	ground.mouse_filter = Control.MOUSE_FILTER_PASS
	ground.set_drag_forwarding(Callable(), _can_drop_on_scene.bind(home), _drop_on_scene.bind(home))
	ground.hide()
	r.add_child(ground)

	# Top-left decorative HUD trim
	add_tex(r, "HudDeco", TEX_DIR + "hud_decoration.png", Helper.rect_from(layout.get("hud_decoration", [0, 0, 1224, 304])))

	# Countdown timer bezel + dynamic LED label (exact PSD Bold 48 / Tracking 100 #ff9400)
	var tr := Helper.rect_from(layout.get("timer_bg", [168, 110, 587, 140]))
	var timer_bg := add_tex(r, "TimerBg", TEX_DIR + "timer_bg.png", tr)
	var ttr := Helper.rect_from(layout.get("timer_text_rect", [243, 145, 419, 68]))
	_time_lbl = add_lbl(r, "TimeLbl", "剩余时间：01:30", ttr, "Bold", 48.0, 100, Color("ff9400"), HORIZONTAL_ALIGNMENT_CENTER)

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

	_lamp_bar = Control.new()
	_lamp_bar.name = "FlashlightCharge"
	_lamp_bar.position = Vector2(0, pfr.end.y - tr.position.y)
	_lamp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamp_bar.hide()
	r.add_child(_lamp_bar)
	# Reuse the timer artwork and type settings before the countdown changes color.
	add_texture(_lamp_bar, "TitleBg", timer_bg.texture, tr)
	_lamp_lbl = _time_lbl.duplicate() as Label
	_lamp_lbl.name = "Title"
	_lamp_bar.add_child(_lamp_lbl)
	add_tex(_lamp_bar, "Frame", TEX_DIR + "power_frame.png", pfr)
	_lamp_fill = _stamina_fill.duplicate() as ColorRect
	_lamp_fill.name = "ChargeFill"
	_lamp_fill.color = Color("f2b84c")
	_lamp_bar.add_child(_lamp_fill)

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

	var frame := Helper.rect_from(layout.hud_bag_bg)
	var hint := Control.new()
	hint.name = "BagHint"
	hint.position = Vector2(frame.position.x, frame.end.y - 94)
	hint.size = Vector2(342, 94)
	r.add_child(hint)
	var hint_area := Rect2(Vector2.ZERO, hint.size)
	add_slot_art(hint, "RedBadge", "res://assets/textures/ui_prepare/drag_hint_badge.png", hint_area)
	add_lbl(hint, "Text", "背包【B】", hint_area, "Medium", 46, 0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(hint, "OpenBag", hint_area, on_bag_toggle, [hint.get_node("RedBadge"), hint.get_node("Text")])

	# Bag and equipment use the same inventory as departure preparation.
	_bag = Control.new()
	_bag.name = "Bag"
	_bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag.hide()
	r.add_child(_bag)
	home.surface_pack = _bag
	_bag.visibility_changed.connect(func():
		hint.visible = not _bag.visible
		ground.visible = _bag.visible
	)
	_bag_frame = frame
	_nominal_cell = int(layout.hud_bag_cell_size)
	var origin: Array = layout.hud_bag_grid_origin
	_grid_offset = Vector2(origin[0], origin[1]) - _bag_frame.position
	_background = add_tex(_bag, "BagBg", TEX_DIR + "hud_bag_bg.png", Rect2(Vector2.ZERO, _bag_frame.size))
	var badge := Helper.rect_from(layout.hud_bag_badge)
	badge.position -= _bag_frame.position
	add_tex(_bag, "BagBadge", TEX_DIR + "hud_bag_badge.png", badge)
	add_lbl(_bag, "BagTitle", "背包", badge, "Medium", 36.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	var key := Helper.rect_from(layout.hud_bag_key_badge)
	key.position -= _bag_frame.position
	add_tex(_bag, "BagKeyBg", TEX_DIR + "key_badge.png", key)
	add_lbl(_bag, "BagKeyLbl", "B", key, "Medium", 24.0, 100, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(_bag, "HudBagBtn", badge.merge(key), on_bag_toggle, [
		_bag.get_node("BagBadge"), _bag.get_node("BagTitle"), _bag.get_node("BagKeyBg"), _bag.get_node("BagKeyLbl")])

	_grid = _new_grid(home, _bag, "BagGrid", "bag", _nominal_cell)
	_gear = Control.new()
	_gear.name = "Equipment"
	_gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag.add_child(_gear)
	var cols: int = _state.grid_size("pocket").x
	var cell := GearLayout.pixels(_bag_frame.size.x - _grid_offset.x * 2, cols)
	_gear.size = Vector2(_bag_frame.size.x, _bag_frame.size.y - 3 * _nominal_cell + cell + 50)
	add_slot_art(_gear, "EquipmentBg", TEX_DIR + "hud_bag_bg.png", Rect2(Vector2.ZERO, _gear.size))
	add_tex(_gear, "Badge", TEX_DIR + "hud_bag_badge.png", badge)
	add_lbl(_gear, "Title", "装备", badge, "Medium", 36.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	_equipment_grid = _new_grid(home, _gear, "WeaponsGrid", "pocket", cell)
	_equipment_grid.position = _grid_offset
	_equipment_grid.size.x = _bag_frame.size.x - _grid_offset.x * 2
	add_tool_keys(_gear, _equipment_grid, home)
	# Tuck the cell above the interaction prompt, outside both sets of draggable items.
	home.battery_panel = make_battery_panel(_gear, Vector2(_gear.size.x + 52, -cell - 16), cell)
	_battery_grid = _new_grid(home, home.battery_panel, "BatteryGrid", "battery", cell)

func _can_drop_on_scene(_at: Vector2, data: Variant, home: Control) -> bool:
	if not _bag.is_visible_in_tree() or not data is Dictionary or data != home.selection:
		return false
	if not _state.can_drop_on_ground(data) or not is_instance_valid(home.surface_block) or not home.surface_block.has_method("drop_cargo"):
		return false
	if home.surface_block.interacting_npc or home.surface_block.inspecting_container or home.surface_block.inspecting_vehicle or home.story.ui.blocking:
		return false
	# Use the same forwarded 3840-space pointer as BagGrid, including on release.
	var at := _grid._pointer
	# The panel backgrounds and decorative badges ignore mouse events.
	var panels := _bag.get_global_rect().merge(_gear.get_global_rect()).grow(42)
	if panels.has_point(at): return false
	if home.battery_panel.is_visible_in_tree() and home.battery_panel.get_global_rect().grow(88).has_point(at): return false
	for key in ["HudDeco", "MinimapBg", "PauseIcon", "PauseKeyBg"]:
		if root3840.get_node(key).get_rect().has_point(at): return false
	if _lamp_bar.visible and _lamp_bar.get_node("TitleBg").get_global_rect().merge(_lamp_bar.get_node("Frame").get_global_rect()).has_point(at): return false
	return home.surface_block.get_global_rect().has_point(at * vp_container.scale)

func _drop_on_scene(at: Vector2, data: Variant, home: Control) -> void:
	if not _can_drop_on_scene(at, data, home): return
	if home.surface_block.drop_cargo(data):
		home.SoundEvents.play("item_place_ui")
		home.show_surface()

func _new_grid(home: Control, parent: Control, grid_name: String, target: String, pixels: int) -> BagGrid:
	var grid := BagGrid.new()
	grid.items = Control.new()
	grid.items.name = target.capitalize() + "Items"
	grid.items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.items.clip_contents = true
	parent.add_child(grid.items)
	grid.name = grid_name
	grid.setup(home, target, pixels)
	parent.add_child(grid)
	home.grids.append(grid)
	return grid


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
	refresh_bag()

func refresh_bag() -> void:
	if not _bag.visible:
		return
	var dims: Vector2i = _state.grid_size("bag")
	if dims.x <= 0 or dims.y <= 0:
		return
	# The PSD frame is authored for three rows. Keep the bottom edge and fit the equipped bag.
	var padding := _bag_frame.size.y - 3 * _nominal_cell
	var bag_bottom := _bag_frame.end.y - _gear.size.y - 52
	var available := Vector2(_bag_frame.size.x - 2 * _grid_offset.x, bag_bottom - padding - 384.0)
	var pixels := mini(_nominal_cell, floori(minf(available.x / dims.x, available.y / dims.y)))
	_grid.cell_size = pixels
	_grid.size = Vector2(dims * pixels)
	_grid.position = _grid_offset
	_bag.size = Vector2(_bag_frame.size.x, padding + _grid.size.y)
	_bag.position = Vector2(_bag_frame.position.x, bag_bottom - _bag.size.y)
	_gear.position = Vector2(0, _bag.size.y + 52)
	_background.size = _bag.size
	_refresh_grid(_grid)
	_refresh_grid(_equipment_grid)
	refresh_tool_keys(_gear, _state)
	_refresh_grid(_battery_grid)
	refresh_charge()

func refresh_charge() -> void:
	var charge: int = _state.installed_charge
	_lamp_bar.visible = _state.flashlight_on and charge > 0
	if _lamp_bar.visible:
		_lamp_lbl.text = "手电电量 %d%%" % charge
		_lamp_fill.size.x = float(_stamina_fill.get_meta("full_w")) * charge / _state.FULL_CHARGE
	var panel := _battery_grid.get_parent()
	var label := panel.get_node_or_null("Charge") as Label
	if not label:
		label = add_lbl(panel, "Charge", "", Rect2(0, _battery_grid.size.y - 46, _battery_grid.size.x, 44), "Medium", 34, 0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		label.add_theme_color_override("font_outline_color", Color("342b44"))
		label.add_theme_constant_override("outline_size", 7)
	label.text = "%d%%" % _state.installed_charge if _state.installed_charge >= 0 else ""

func _refresh_grid(grid: BagGrid) -> void:
	var dims: Vector2i = _state.grid_size(grid.container)
	var pixels := grid.cell_size
	grid.items.position = grid.position
	grid.items.size = grid.size
	for child in grid.items.get_children():
		grid.items.remove_child(child)
		child.queue_free()
	var cell_tex := load(TEX_DIR + "hud_bag_cell.png") as Texture2D
	for y in dims.y:
		for x in dims.x:
			var cell := TextureRect.new()
			cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			cell.texture = cell_tex
			cell.position = grid.cell_origin(Vector2i(x, y))
			cell.size = Vector2.ONE * pixels
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.items.add_child(cell)
	for entry in _state.entries(grid.container):
		var box: Rect2i = _state.item_rect(entry)
		var tex: Texture2D = _state.ITEM_DEFINITIONS[entry.kind].texture
		var rect := Rect2(grid.cell_origin(box.position), box.size * pixels)
		Helper.rarity_plate(grid.items, rect, _state.rarity_color(entry.kind))
		if tex:
			var turn: bool = _state.Equipment.icon_rotated(grid.container, entry.kind, entry.rotated)
			var sp := Helper.make_outlined_sprite(tex, rect.size - Vector2(14, 14), turn, entry.get("mirrored", false), Color.WHITE, 2.5)
			sp.position += rect.position + Vector2(7, 7)
			if entry.kind == "old_suit_cell":
				sp.material = null
				sp.modulate = Color("878787")
			grid.items.add_child(sp)
	grid.queue_redraw()

# Keep the normal cargo interactions, using the PSD art beneath this input layer.
class BagGrid extends "res://scripts/cargo_grid.gd":
	func _tooltip_title(entry: Dictionary) -> String:
		return host.state.item_name(entry.kind)

	func _make_custom_tooltip(for_text: String) -> Object:
		# The interaction prompt is in the main viewport, the bag is supersampled.
		var prompt: Label = host.surface_prompt
		var viewport_scale := (get_viewport().get_parent() as SubViewportContainer).scale.y
		var font_px := roundi(prompt.get_theme_font_size("font_size") / viewport_scale)
		var label := Label.new()
		label.add_theme_font_override("font", prompt.get_theme_font("font"))
		label.add_theme_font_size_override("font_size", font_px)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.text = for_text
		var background := StyleBoxFlat.new()
		background.bg_color = Color("252527ed")
		background.content_margin_left = 30
		background.content_margin_right = 30
		background.content_margin_top = 18
		background.content_margin_bottom = 18
		label.add_theme_stylebox_override("normal", background)
		label.custom_minimum_size.x = font_px * 20.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return label

	var items: Control
	var _pointer := Vector2.ZERO

	func _input(event: InputEvent) -> void:
		if event is InputEventMouse and is_visible_in_tree():
			# Forwarded mouse events already use the HUD viewport's 3840×2160 coordinates.
			_pointer = event.position

	func cell_origin(cell: Vector2i) -> Vector2:
		if container != "pocket": return super.cell_origin(cell)
		return Vector2(GearLayout.x(cell.x, cell_size), cell.y * cell_size)

	func cell_at(at: Vector2) -> Vector2i:
		if container != "pocket": return super.cell_at(at)
		return Vector2i(GearLayout.column_at(at.x, cell_size, host.state.grid_size(container).x), floori(at.y / cell_size))

	func _pointer_in_grid() -> Vector2:
		return get_global_transform_with_canvas().affine_inverse() * _pointer

	func _draw() -> void:
		drawn_textures.clear()
		if host.selection.is_empty():
			return
		if is_instance_valid(_carried):
			_carried.queue_redraw()
		if host.selection.source == container:
			var selected: Dictionary = host.state.picked(container, host.selection.id)
			if not selected.is_empty():
				for cell in host.state.item_cells(selected):
					draw_rect(Rect2(cell_origin(cell), Vector2.ONE * cell_size).grow(-3), Color.WHITE, false, 5)
		_draw_placement(host.state.grid_size(container))
