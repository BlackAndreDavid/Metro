extends "res://scripts/ui/psd_viewport_ui.gd"
## PSD-faithful 3840x2160 prepare-re.psd departure setup scene with vertically scrolling locker viewport
## unlocked/locked bag grid, equipment bar, suit selection, and launch button.

const SoundEvents = preload("res://scripts/core/sound_events.gd")
const GridScript = preload("res://scripts/ui/draggable_locker_grid.gd")
const TEX_DIR := "res://assets/textures/ui_prepare/"
const HINT_FONT_SIZE := 44.0
const LAYOUT_PATH := "res://content/prepare_psd_layout.json"
const SOFT_LIGHT_SHADER := preload("res://assets/shaders/soft_light.gdshader")

var home: Control
var state: RefCounted
var _layout: Dictionary = {}
var _locker_grid: Control
var _bag_grid: Control
var _backpack_grid: Control
var _weapons_grid: Control
var _battery_grid: Control
var _status_lbl: Label
var _suit_normal_bg: TextureRect
var _suit_heavy_bg: TextureRect


func configure(owner_home: Control, message: String = "") -> void:
	home = owner_home
	state = owner_home.state
	_layout = Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(false)

	add_tex(r, "Bg", TEX_DIR + "prepare_bg.png", Rect2(0, 0, 3840, 2160))

	# Current station LED label (exact PSD Bold 60 x 1.297 = 78 / Tracking 100)
	var lr := Helper.rect_from(_layout.get("location_text_rect", [1542, 248, 743, 78]))
	var stxt := "当前位于： %s" % state.station
	var l_sh := add_lbl(r, "LocShadow", stxt, Rect2(lr.position.x - 40, lr.position.y - 12, lr.size.x + 80, lr.size.y + 24), "Bold", 78.0, 100, Color("f15a24"), HORIZONTAL_ALIGNMENT_CENTER)
	l_sh.add_theme_color_override("font_outline_color", Color("f15a24"))
	l_sh.add_theme_constant_override("outline_size", 6)
	add_lbl(r, "LocLbl", stxt, Rect2(lr.position.x - 40, lr.position.y - 12, lr.size.x + 80, lr.size.y + 24), "Bold", 78.0, 100, Color("f7931e"), HORIZONTAL_ALIGNMENT_CENTER)

	# Section badges
	add_tex(r, "BadgeLocker", TEX_DIR + "badge_locker.png", Rect2(194, 338, 335, 122))
	add_lbl(r, "LockerTitle", "储物柜", Rect2(202, 346, 319, 106), "Medium", 60.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var hr := Helper.rect_from(_layout.get("drag_hint_badge", [460, 355, 392, 84]))
	add_tex(r, "DragHintBg", TEX_DIR + "drag_hint_badge.png", hr)
	add_lbl(r, "DragHintLbl", "滚动翻页", hr, "Medium", HINT_FONT_SIZE, 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

	add_tex(r, "BadgeBag", TEX_DIR + "badge_bag.png", Rect2(2425, 338, 335, 122))
	add_lbl(r, "BagTitle", "背包", Rect2(2433, 346, 319, 106), "Medium", 60.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	add_tex(r, "BadgeWeapons", TEX_DIR + "badge_weapons.png", Rect2(2425, 1325, 335, 122))
	add_lbl(r, "WeaponsTitle", "装备", Rect2(2433, 1333, 319, 106), "Medium", 60.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var cell_ok := load(TEX_DIR + "cell_unlocked.png") as Texture2D
	var cell_no := load(TEX_DIR + "cell_locked.png") as Texture2D
	var cs := int(_layout.get("cell_size", 180))

	# Stack the two halves of the cabin locker without turning the items.
	var lv := Helper.rect_from(_layout.get("locker_viewport", [264, 540, 1080, 1260]))
	_locker_grid = GridScript.new()
	_locker_grid.name = "LockerGrid"
	_locker_grid.position = lv.position
	_locker_grid.vertical_locker = true
	_locker_grid.setup(state, "locker", lv.size, cell_ok, null, cs)
	_locker_grid.item_dropped.connect(_on_drop)
	_locker_grid.quick_transferred.connect(refresh_inventory)
	r.add_child(_locker_grid)

	var backpack_panel := make_slot_panel(r, Vector2(2030, 785), 240, "BackpackPanel", _backpack_title())
	_backpack_grid = GridScript.new()
	_backpack_grid.name = "BackpackGrid"
	_backpack_grid.setup(state, "backpack", backpack_panel.size, cell_ok, null, int(backpack_panel.size.x))
	_backpack_grid.item_dropped.connect(_on_drop)
	_backpack_grid.quick_transferred.connect(refresh_inventory)
	backpack_panel.add_child(_backpack_grid)

	# Fit the equipped backpack within the authored panel.
	var bo: Array = _layout.get("bag_origin", [2476, 540])
	_bag_grid = GridScript.new()
	_bag_grid.name = "BagGrid"
	_bag_grid.position = Vector2(float(bo[0]), float(bo[1]))
	_bag_grid.grid_cols = int(_layout.get("bag_cols", 6))
	_bag_grid.grid_rows = int(_layout.get("bag_rows", 4))
	_bag_grid.setup(state, "bag", Vector2(6 * cs, 4 * cs), cell_ok, cell_no, cs)
	_bag_grid.item_dropped.connect(_on_drop)
	_bag_grid.quick_transferred.connect(refresh_inventory)
	r.add_child(_bag_grid)
	var collapsed := add_lbl(r, "BagClosed", "按 B 展开背包", _bag_grid.get_rect(), "Medium", 56, 25, Color("342b44"), HORIZONTAL_ALIGNMENT_CENTER)
	collapsed.hide()

	# The same equipment row is shown when the exploration bag opens.
	var wo: Array = _layout.get("weapons_origin", [2476, 1531])
	_weapons_grid = GridScript.new()
	_weapons_grid.name = "WeaponsGrid"
	_weapons_grid.position = Vector2(float(wo[0]), float(wo[1]) - 55)
	var row: Vector2i = state.grid_size("pocket")
	_weapons_grid.grid_cols = row.x
	_weapons_grid.grid_rows = row.y
	var gear_cell := GearLayout.pixels(row.x * cs, row.x)
	_weapons_grid.setup(state, "pocket", Vector2(row.x * cs, gear_cell), cell_ok, null, gear_cell)
	_weapons_grid.item_dropped.connect(_on_drop)
	_weapons_grid.quick_transferred.connect(refresh_inventory)
	_weapons_grid.item_clicked.connect(_on_equipment_clicked)
	r.add_child(_weapons_grid)
	add_tool_keys(r, _weapons_grid, home)
	refresh_tool_keys(r, state)

	home.battery_panel = make_battery_panel(r, _weapons_grid.position - Vector2(cs * 1.85, 0), cs)
	_battery_grid = GridScript.new()
	_battery_grid.name = "BatteryGrid"
	_battery_grid.setup(state, "battery", Vector2.ONE * cs, cell_ok, null, cs)
	_battery_grid.item_dropped.connect(_on_drop)
	_battery_grid.quick_transferred.connect(refresh_inventory)
	home.battery_panel.add_child(_battery_grid)

	# Suit toggles
	var sn := Helper.rect_from(_layout.get("suit_normal", [2497, 1740, 511, 120]))
	var sh := Helper.rect_from(_layout.get("suit_heavy", [3012, 1740, 511, 120]))
	add_lbl(r, "NormalRent", "租金 %d 度" % state.suit_rent(false), Rect2(sn.position.x, sn.position.y - 65, sn.size.x, 58), "Medium", 36, 25, Color("342b44"), HORIZONTAL_ALIGNMENT_CENTER)
	add_lbl(r, "HeavyRent", "租金 %d 度 · 押金 %d 度" % [state.suit_rent(true), state.HEAVY_DEPOSIT], Rect2(sh.position.x, sh.position.y - 65, sh.size.x, 58), "Medium", 36, 25, Color("342b44"), HORIZONTAL_ALIGNMENT_CENTER)
	_suit_normal_bg = add_tex(r, "SuitNormalBg", TEX_DIR + "suit_btn_normal.png", sn)
	var sn_lbl := add_lbl(r, "SuitNormalLbl", "普通防护服", sn, "Medium", 48.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "SuitNormalBtn", sn, func():
		if home.loadout.get("heavy",false): SoundEvents.play("suit_toggle")
		home.loadout["heavy"] = false
		_refresh_suits()
	, [_suit_normal_bg, sn_lbl])
	_suit_heavy_bg = add_tex(r, "SuitHeavyBg", TEX_DIR + "suit_btn_heavy.png", sh)
	var sh_lbl := add_lbl(r, "SuitHeavyLbl", "高级防护服", sh, "Medium", 48.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "SuitHeavyBtn", sh, func():
		if not home.loadout.get("heavy",false): SoundEvents.play("suit_toggle")
		home.loadout["heavy"] = true
		_refresh_suits()
	, [_suit_heavy_bg, sh_lbl])

	# Bottom start bar
	var sb := Helper.rect_from(_layout.get("start_bar", [949, 1807, 1942, 353]))
	add_tex(r, "StartBar", TEX_DIR + "start_bar.png", sb)
	var start_hit := Helper.rect_from(_layout.get("start_hit", [1639, 1904, 580, 119]))
	var start_lbl := add_lbl(r, "StartLbl", "出发探索", start_hit, "Bold", 72.0, 100, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	start_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var start_button := Helper.make_invisible_btn(r, "StartBtn", start_hit, func(): _leave_page.call_deferred(home.confirm_departure), [start_lbl])
	if home.has_authored_street(home.state.station):
		var face := Polygon2D.new()
		face.name = "StartFace"
		face.position = start_hit.position
		var w := start_hit.size.x
		var h := start_hit.size.y
		face.polygon = PackedVector2Array([Vector2(50,0), Vector2(w-20,0), Vector2(w,20), Vector2(w-50,h), Vector2(20,h), Vector2(0,h-20)])
		face.color = Color("955144") # Same red as drag_hint_badge.png
		r.add_child(face)
		r.move_child(face, start_lbl.get_index())
	else:
		start_button.disabled = true
		message = home.NO_AUTHORED_STREET

	# Back button top-left (dark badge so text is crisp over ceiling handrail)
	var back_r := Rect2(194, 118, 250, 92)
	var back_bg := add_tex(r, "BackBadge", TEX_DIR + "badge_locker.png", back_r)
	var back_lbl := add_lbl(r, "BackLbl", "返回", Rect2(back_r.position.x + 8, back_r.position.y + 4, back_r.size.x - 16, back_r.size.y - 8), "Medium", HINT_FONT_SIZE, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "BackBtn", back_r, func(): _leave_page.call_deferred(home.show_cabin), [back_bg, back_lbl])

	_status_lbl = add_lbl(r, "StatusLbl", message, Rect2(1380, 1730, 1020, 64), "Medium", 32.0, 50, Color("f7931e"), HORIZONTAL_ALIGNMENT_CENTER)
	home.status = _status_lbl
	_refresh_suits()

	# Top SoftLight dark_angle
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	r.add_child(bbc)
	var da := add_tex(r, "DarkAngle", TEX_DIR + "dark_angle_0.png", Rect2(0, 0, 3840, 2160))
	var dmat := ShaderMaterial.new()
	dmat.shader = SOFT_LIGHT_SHADER
	dmat.set_shader_parameter("layer_b", load(TEX_DIR + "dark_angle_1.png") as Texture2D)
	var ops: Array = _layout.get("dark_angle_opacities", [0.6, 0.6])
	dmat.set_shader_parameter("opacity_a", float(ops[0]))
	dmat.set_shader_parameter("opacity_b", float(ops[1]))
	da.material = dmat


func _leave_page(action: Callable) -> void:
	# Finish dispatching the SubViewport click and ignore extra clicks on a retired page.
	if is_inside_tree():
		action.call()


func _on_equipment_clicked(_container: String, entry: Dictionary) -> void:
	if entry.kind == "flashlight":
		home.toggle_battery_slot()

func battery_focus() -> Control:
	if home.battery_panel.visible: return _battery_grid
	var lamp: Dictionary = state.equipped_flashlight()
	if lamp.is_empty(): return _weapons_grid
	return _weapons_grid.get_node_or_null("Content/Items/Pocket_%d" % lamp.id)

func _refresh_suits() -> void:
	var heavy: bool = bool(home.loadout.get("heavy", false)) if home != null else false
	var tex_sel := load(TEX_DIR + "suit_btn_normal.png") as Texture2D
	var tex_unsel := load(TEX_DIR + "suit_btn_heavy.png") as Texture2D
	_suit_normal_bg.texture = tex_unsel if heavy else tex_sel
	_suit_heavy_bg.texture = tex_sel if heavy else tex_unsel
	_suit_normal_bg.modulate = Color.WHITE
	_suit_heavy_bg.modulate = Color.WHITE
	var start_button := root3840.get_node("StartBtn") as Button
	var face := root3840.get_node_or_null("StartFace") as Polygon2D
	if face:
		var blocked: bool = state.radiation_blocked(state.station, heavy)
		start_button.disabled = blocked
		face.visible = not blocked
		if blocked:
			_status_lbl.text = state.HIGH_RADIATION_NOTICE
		elif _status_lbl.text == state.HIGH_RADIATION_NOTICE:
			_status_lbl.text = ""
	var start_lbl := root3840.get_node("StartLbl") as Label
	start_lbl.add_theme_color_override("font_color", Color("352f45") if start_button.disabled else Color.WHITE)


func _on_drop(payload: Dictionary, target: String, cell: Vector2i) -> void:
	var sel := {"source": str(payload.source), "id": int(payload.id), "rotated": bool(payload.get("rotated", false)), "mirrored": bool(payload.get("mirrored", false))}
	if state.place(sel, target, cell):
		SoundEvents.play("battery_swap" if target == "battery" or sel.source == "battery" else "item_place_ui")
		refresh_inventory()
	else:
		_status_lbl.text = "该位置无法放置，请旋转或选择其他空位。"
		SoundEvents.play("ui_error")


func _backpack_title() -> String:
	return state.item_name(state.backpack_item.kind) if not state.backpack_item.is_empty() else "背包槽"

func refresh_inventory(message: String = "") -> void:
	_backpack_grid.refresh()
	_backpack_grid.get_parent().get_node("Title").text = _backpack_title()
	if _locker_grid != null:
		_locker_grid.refresh()
	if _bag_grid != null:
		_bag_grid.refresh()
	if _weapons_grid != null:
		_weapons_grid.refresh()
		refresh_tool_keys(root3840, state)
	if _battery_grid != null:
		_battery_grid.refresh()
		if state.equipped_flashlight().is_empty(): home.close_battery_slot()
	if not message.is_empty() and _status_lbl != null:
		_status_lbl.text = message


func toggle_bag() -> void:
	_bag_grid.visible = not _bag_grid.visible
	root3840.get_node("BagClosed").visible = not _bag_grid.visible
