extends "res://scripts/ui/psd_viewport_ui.gd"
## PSD-faithful 3840x2160 prepare-re.psd departure setup scene with draggable 6x7 locker viewport
## ("可自由拖动查看完整范围"), unlocked/locked bag grid, equipment bar, suit selection, and launch button.

const GridScript = preload("res://scripts/ui/draggable_locker_grid.gd")
const TEX_DIR := "res://assets/textures/ui_prepare/"
const LAYOUT_PATH := "res://content/prepare_psd_layout.json"
const SOFT_LIGHT_SHADER := preload("res://assets/shaders/soft_light.gdshader")

var home: Control
var state: RefCounted
var _layout: Dictionary = {}
var _locker_grid: Control
var _bag_grid: Control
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

	# Exact PSD drag-hint badge ("可自由拖动查看完整范围", 24px / Tracking 100)
	var hr := Helper.rect_from(_layout.get("drag_hint_badge", [460, 355, 392, 84]))
	add_tex(r, "DragHintBg", TEX_DIR + "drag_hint_badge.png", hr)
	add_lbl(r, "DragHintLbl", "可自由拖动查看完整范围", hr, "Medium", 24.0, 100, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

	add_tex(r, "BadgeBag", TEX_DIR + "badge_bag.png", Rect2(2425, 338, 335, 122))
	add_lbl(r, "BagTitle", "背包", Rect2(2433, 346, 319, 106), "Medium", 60.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	add_tex(r, "BadgeWeapons", TEX_DIR + "badge_weapons.png", Rect2(2425, 1325, 335, 122))
	add_lbl(r, "WeaponsTitle", "装备", Rect2(2433, 1333, 319, 106), "Medium", 60.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var cell_ok := load(TEX_DIR + "cell_unlocked.png") as Texture2D
	var cell_no := load(TEX_DIR + "cell_locked.png") as Texture2D
	var cs := int(_layout.get("cell_size", 180))

	# Left draggable locker viewport (6x7 visible window over full 12x7 state.locker!)
	var lv := Helper.rect_from(_layout.get("locker_viewport", [264, 540, 1080, 1260]))
	_locker_grid = GridScript.new()
	_locker_grid.name = "LockerGrid"
	_locker_grid.position = lv.position
	_locker_grid.grid_cols = state.grid_size("locker").x
	_locker_grid.grid_rows = state.grid_size("locker").y
	_locker_grid.setup(state, "locker", lv.size, cell_ok, null, cs)
	_locker_grid.item_dropped.connect(_on_drop)
	_locker_grid.quick_transferred.connect(refresh_inventory)
	r.add_child(_locker_grid)

	# Upper right bag grid (6x4 with unlocked/locked cell rendering)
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
	_weapons_grid.setup(state, "pocket", Vector2(row * cs), cell_ok, null, cs)
	_weapons_grid.item_dropped.connect(_on_drop)
	_weapons_grid.quick_transferred.connect(refresh_inventory)
	_weapons_grid.item_clicked.connect(_on_equipment_clicked)
	r.add_child(_weapons_grid)
	add_tool_keys(r, _weapons_grid)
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
	_suit_normal_bg = add_tex(r, "SuitNormalBg", TEX_DIR + "suit_btn_normal.png", sn)
	add_lbl(r, "SuitNormalLbl", "普通防护服", sn, "Medium", 48.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "SuitNormalBtn", sn, func():
		home.loadout["heavy"] = false
		_refresh_suits()
	)
	_suit_heavy_bg = add_tex(r, "SuitHeavyBg", TEX_DIR + "suit_btn_heavy.png", sh)
	add_lbl(r, "SuitHeavyLbl", "高级防护服", sh, "Medium", 48.0, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "SuitHeavyBtn", sh, func():
		home.loadout["heavy"] = true
		_refresh_suits()
	)
	_refresh_suits()

	# Bottom start bar
	var sb := Helper.rect_from(_layout.get("start_bar", [949, 1807, 1942, 353]))
	add_tex(r, "StartBar", TEX_DIR + "start_bar.png", sb)
	var start_hit := Helper.rect_from(_layout.get("start_hit", [1639, 1904, 580, 119]))
	var start_lbl := add_lbl(r, "StartLbl", "出发探索", start_hit, "Bold", 72.0, 100, Color("352f45"), HORIZONTAL_ALIGNMENT_CENTER)
	start_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var start_button := Helper.make_invisible_btn(r, "StartBtn", start_hit, func(): home.confirm_departure())
	if not home.STREET_DISTRICT.has_station(home.state.station):
		start_button.disabled = true
		message = home.NO_AUTHORED_STREET

	# Back button top-left (dark badge so text is crisp over ceiling handrail)
	var back_r := Rect2(194, 118, 250, 92)
	add_tex(r, "BackBadge", TEX_DIR + "badge_locker.png", back_r)
	add_lbl(r, "BackLbl", "返回", Rect2(back_r.position.x + 8, back_r.position.y + 4, back_r.size.x - 16, back_r.size.y - 8), "Medium", 44.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "BackBtn", back_r, func(): home.show_cabin(""))

	_status_lbl = add_lbl(r, "StatusLbl", message, Rect2(1380, 1730, 1020, 64), "Medium", 32.0, 50, Color("f7931e"), HORIZONTAL_ALIGNMENT_CENTER)
	home.status = _status_lbl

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


func _on_drop(payload: Dictionary, target: String, cell: Vector2i) -> void:
	var sel := {"source": str(payload.source), "id": int(payload.id), "rotated": bool(payload.get("rotated", false)), "mirrored": bool(payload.get("mirrored", false))}
	if state.place(sel, target, cell):
		refresh_inventory()
	else:
		_status_lbl.text = "该位置无法放置，请旋转或选择其他空位。"


func refresh_inventory(message: String = "") -> void:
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
