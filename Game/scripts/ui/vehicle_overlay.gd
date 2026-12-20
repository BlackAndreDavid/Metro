extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent PSD-styled abandoned vehicle salvage overlay matching ui_charging/ui_rest/ui_load.

signal closed
signal part_requested(kind: String)

const AutoRepair = preload("res://scripts/auto_repair.gd")
const PANEL_TEX := "res://assets/textures/ui_load/panel_bg.png"
const TITLE_BADGE_TEX := "res://assets/textures/ui_charging/title_badge.png"
const CLOSE_BTN_TEX := "res://assets/textures/ui_charging/close_btn.png"
const ACTION_BTN_TEX := "res://assets/textures/ui_charging/action_btn.png"

const COLOR_INK := Color("342b44")
const COLOR_DIM := Color("6a6275")
const COLOR_MUTED := Color("8c8796")
const COLOR_LIGHT := Color("cccccc")
const COLOR_OK := Color("2f6f5e")
const COLOR_WARN := Color("b45309")

const PANEL_RECT := Rect2(1070, 390, 1700, 1380)
const TITLE_RECT := Rect2(1038, 360, 480, 128)
const CLOSE_RECT := Rect2(2640, 396, 118, 70)

var home: Control
var state: RefCounted
var vehicle_id := ""
var _body: Control
var _status_lbl: Label
var _count_lbl: Label
var _footer_lbl: Label


func configure(owner_home: Control, target_vehicle_id: String, message: String = "") -> void:
	home = owner_home
	state = owner_home.state
	vehicle_id = target_vehicle_id
	var r := build_viewport(true)

	# Dark dim scrim behind modal matching rest/confirm overlays
	var dim := ColorRect.new()
	dim.name = "DarkMask"
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.05, 0.04, 0.08, 0.50)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	# NinePatch crisp white window matching ui_load/ui_rest/ui_charging
	var panel_bg := NinePatchRect.new()
	panel_bg.name = "PanelBg"
	panel_bg.texture = load(PANEL_TEX) as Texture2D
	panel_bg.position = PANEL_RECT.position
	panel_bg.size = PANEL_RECT.size
	panel_bg.patch_margin_left = 64
	panel_bg.patch_margin_right = 64
	panel_bg.patch_margin_top = 64
	panel_bg.patch_margin_bottom = 64
	panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(panel_bg)

	add_tex(r, "TitleBadge", TITLE_BADGE_TEX, TITLE_RECT)
	add_lbl(r, "Title", "废弃汽车", TITLE_RECT, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	var cbg := add_tex(r, "CloseBg", CLOSE_BTN_TEX, CLOSE_RECT)
	var close_btn := Helper.make_invisible_btn(r, "Close", CLOSE_RECT, func(): closed.emit(), [cbg])

	_status_lbl = add_lbl(r, "StatusLbl", "", Rect2(1170, 522, 1080, 62), "Medium", 36.0, 60, COLOR_OK)
	_count_lbl = add_lbl(r, "CountLbl", "", Rect2(2260, 522, 410, 62), "Medium", 34.0, 50, COLOR_DIM, HORIZONTAL_ALIGNMENT_RIGHT)

	_body = Control.new()
	_body.name = "PartsList"
	_body.size = Vector2(3840, 2160)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_body)

	_footer_lbl = add_lbl(r, "FooterLbl", "", Rect2(1170, 1592, 1500, 74), "Medium", 30.0, 40, COLOR_DIM, HORIZONTAL_ALIGNMENT_CENTER)

	# Keep close button above all dynamic content so clicks are never intercepted
	r.move_child(close_btn, -1)

	refresh(message)


func refresh(message: String = "", is_error: bool = false) -> void:
	if state == null or _body == null:
		return
	for ch in _body.get_children():
		_body.remove_child(ch)
		ch.queue_free()

	var equipped: bool = state.gear.wrench_equipped
	_status_lbl.text = "汽修 %d 级 · %s" % [state.auto_repair_level, "扳手已装备" if equipped else "需要装备扳手"]
	_status_lbl.add_theme_color_override("font_color", COLOR_OK if equipped else COLOR_WARN)

	var total := 0
	var taken_count := 0
	var y := 616.0
	const ROW_X := 1170.0
	const ROW_W := 1500.0
	const ROW_H := 168.0
	const ROW_GAP := 22.0

	for course in AutoRepair.COURSES:
		for kind in course.parts:
			total += 1
			var required := AutoRepair.required_level(kind)
			var taken: bool = state.vehicle_part_taken(vehicle_id, kind)
			if taken:
				taken_count += 1
			var level_ok: bool = state.auto_repair_level >= required
			var can_take: bool = equipped and not taken and level_ok
			var rarity_col: Color = state.rarity_color(kind)
			var dims: Vector2i = state.footprint(kind)

			# Row card background
			var row_bg := Panel.new()
			row_bg.name = "Row_%s" % kind
			row_bg.position = Vector2(ROW_X, y)
			row_bg.size = Vector2(ROW_W, ROW_H)
			row_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var rstyle := StyleBoxFlat.new()
			rstyle.bg_color = Color("f4f3f7") if not taken else Color("eae8ef")
			rstyle.border_color = Color("d2cddc") if not taken else Color("dcd9e3")
			rstyle.set_border_width_all(2)
			rstyle.set_corner_radius_all(8)
			row_bg.add_theme_stylebox_override("panel", rstyle)
			_body.add_child(row_bg)

			# Left rarity accent bar
			var bar := ColorRect.new()
			bar.position = Vector2(ROW_X + 2, y + 10)
			bar.size = Vector2(10, ROW_H - 20)
			bar.color = Color(rarity_col.r, rarity_col.g, rarity_col.b, 0.90) if not taken else Color("b9b4c2")
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_body.add_child(bar)

			# Item thumbnail box + icon
			var icon_rect := Rect2(ROW_X + 34, y + 22, 124, 124)
			var thumb_bg := Panel.new()
			thumb_bg.name = "Thumb_%s" % kind
			thumb_bg.clip_contents = true
			thumb_bg.position = icon_rect.position
			thumb_bg.size = icon_rect.size
			thumb_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tstyle := StyleBoxFlat.new()
			tstyle.bg_color = Color(rarity_col.r, rarity_col.g, rarity_col.b, 0.16 if not taken else 0.06)
			tstyle.border_color = Color(rarity_col.r, rarity_col.g, rarity_col.b, 0.55 if not taken else 0.22)
			tstyle.set_border_width_all(2)
			tstyle.set_corner_radius_all(6)
			thumb_bg.add_theme_stylebox_override("panel", tstyle)
			_body.add_child(thumb_bg)

			var tex: Texture2D = state.ITEM_DEFINITIONS[kind].texture if state.ITEM_DEFINITIONS.has(kind) else null
			if tex != null:
				var icon := TextureRect.new()
				icon.name = "Icon"
				# Ignore the source texture's minimum size before assigning the inset.
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.texture = tex
				icon.modulate = Color.WHITE if not taken else Color(0.65, 0.65, 0.70, 0.45)
				icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				thumb_bg.add_child(icon)
				icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)

			# Part name & metadata
			var name_col := COLOR_INK if not taken else COLOR_MUTED
			add_lbl(_body, "Name_%s" % kind, state.item_name(kind), Rect2(ROW_X + 188, y + 26, 860, 62), "Medium", 44.0, 40, name_col)
			var meta_txt := "占格 %d×%d  ·  需汽修 %d 级" % [dims.x, dims.y, required]
			add_lbl(_body, "Meta_%s" % kind, meta_txt, Rect2(ROW_X + 188, y + 92, 860, 46), "Regular", 30.0, 30, COLOR_DIM if not taken else COLOR_MUTED)

			# Right action button / status chip
			var btn_rect := Rect2(ROW_X + ROW_W - 352, y + 36, 320, 96)
			if taken:
				var chip := Panel.new()
				chip.position = btn_rect.position
				chip.size = btn_rect.size
				chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var cstyle := StyleBoxFlat.new()
				cstyle.bg_color = Color("e0dde6")
				cstyle.border_color = Color("c6c2ce")
				cstyle.set_border_width_all(2)
				cstyle.set_corner_radius_all(4)
				chip.add_theme_stylebox_override("panel", cstyle)
				_body.add_child(chip)
				add_lbl(_body, "TakenLbl_%s" % kind, "已拆除", btn_rect, "Medium", 34.0, 25, COLOR_DIM, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				var btn_txt := "拆下并收纳" if level_ok and equipped else ("需汽修 %d 级" % required if not level_ok else "需装备扳手")
				var bbg := add_tex(_body, "BtnBg_%s" % kind, ACTION_BTN_TEX, btn_rect)
				bbg.modulate = Color.WHITE if can_take else Color(1, 1, 1, 0.42)
				var blbl := add_lbl(_body, "BtnLbl_%s" % kind, btn_txt, btn_rect, "Medium", 34.0, 25, COLOR_LIGHT if can_take else Color("f3ecee"), HORIZONTAL_ALIGNMENT_CENTER)
				if can_take:
					Helper.make_invisible_btn(_body, "Take_%s" % kind, btn_rect, func(): part_requested.emit(kind), [bbg, blbl])

			y += ROW_H + ROW_GAP

	_count_lbl.text = "已拆 %d / %d" % [taken_count, total]

	if message.is_empty():
		_footer_lbl.text = "拆下的零件将自动放入背包，请留意空位  ·  按 Esc 关闭"
		_footer_lbl.add_theme_color_override("font_color", COLOR_DIM)
	else:
		_footer_lbl.text = message
		_footer_lbl.add_theme_color_override("font_color", COLOR_WARN if is_error else COLOR_OK)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
