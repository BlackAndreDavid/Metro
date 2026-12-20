extends Control
## PSD-faithful 3840x2160 skills / auto-repair training page driven by techtree_psd_layout.json.

const AutoRepair = preload("res://scripts/auto_repair.gd")
const LAYOUT_PATH := "res://content/techtree_psd_layout.json"
const TEX_DIR := "res://assets/textures/ui_techtree/"

const COLOR_TITLE_LIGHT := Color("d1d5d6")
const COLOR_INK := Color("342743")
const COLOR_LOCKED_TEXT := Color("cccccc")
const LEVEL_NAMES := ["一级", "二级", "三级"]

signal back_requested
signal enroll_requested(level: int)

var home: Control
var state: RefCounted
var _layout: Dictionary = {}

var _f_title_bold_60: FontVariation
var _f_heading_bold_120: FontVariation
var _f_course_med_48: FontVariation
var _f_cta_bold_48: FontVariation
var _f_badge_med_36: FontVariation
var _f_body_reg_36: FontVariation
var _f_return_med_48: FontVariation

var _wheel_bg_layer: Control
var _courses_layer: Control
var _left_wheels_layer: Control
var _account_label: Label
var _status_label: Label


func _ready() -> void:
	_load_layout()
	_ensure_fonts()
	var root3840 := $ViewportContainer/Viewport/Root3840
	_wheel_bg_layer = root3840.get_node("WheelBgLayer")
	_courses_layer = root3840.get_node("CoursesLayer")
	_left_wheels_layer = root3840.get_node("LeftWheelsLayer")
	_account_label = root3840.get_node("AccountBadge")
	_status_label = root3840.get_node("StatusLabel")

	var title_shadow := root3840.get_node("TitleShadow") as Label
	var title_lbl := root3840.get_node("TitleLabel") as Label
	for lbl in [title_shadow, title_lbl]:
		lbl.add_theme_font_override("font", _f_title_bold_60)
		lbl.add_theme_font_size_override("font_size", 60)

	var heading := root3840.get_node("SkillHeading") as Label
	heading.add_theme_font_override("font", _f_heading_bold_120)
	heading.add_theme_font_size_override("font_size", 120)

	_account_label.add_theme_font_override("font", _f_badge_med_36)
	_account_label.add_theme_font_size_override("font_size", 36)

	_status_label.add_theme_font_override("font", _f_badge_med_36)
	_status_label.add_theme_font_size_override("font_size", 36)

	var ret_btn := root3840.get_node("ReturnBtn") as TextureButton
	preload("res://scripts/ui/juicy_button_fx.gd").bind(ret_btn, [ret_btn], 6.0, 1.06, 1.14)
	ret_btn.pressed.connect(func():
		back_requested.emit()
	)
	var ret_lbl := ret_btn.get_node("ReturnLabel") as Label
	ret_lbl.add_theme_font_override("font", _f_return_med_48)
	ret_lbl.add_theme_font_size_override("font_size", 48)

	var da := root3840.get_node("DarkAngle") as TextureRect
	var ops: Array = _layout.get("dark_angle_opacities", [0.6, 0.6])
	if da.material is ShaderMaterial and ops.size() >= 2:
		(da.material as ShaderMaterial).set_shader_parameter("opacity_a", float(ops[0]))
		(da.material as ShaderMaterial).set_shader_parameter("opacity_b", float(ops[1]))


func configure(owner_home: Control, message: String = "") -> void:
	home = owner_home
	state = owner_home.state
	if not is_node_ready():
		await ready
	refresh(message)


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
	if _f_title_bold_60 != null:
		return
	const BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
	const MED := "res://assets/fonts/NotoSansSC-Medium.ttf"
	const REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
	_f_title_bold_60 = _make_font(BOLD, 60, 100)
	_f_heading_bold_120 = _make_font(BOLD, 120, 25)
	_f_course_med_48 = _make_font(MED, 48, 25)
	_f_cta_bold_48 = _make_font(BOLD, 48, 25)
	_f_badge_med_36 = _make_font(MED, 36, 25)
	_f_body_reg_36 = _make_font(REG, 36, 100)
	_f_return_med_48 = _make_font(MED, 48, 25)


func _clear(node: Control) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _rect_from(arr: Array) -> Rect2:
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


func _tex(fname: String) -> Texture2D:
	return load(TEX_DIR + fname) as Texture2D


func _energy_str(val: float) -> String:
	if home != null and home.has_method("energy_text"):
		return home.energy_text(val)
	var r := snappedf(val, 0.1)
	return str(roundi(r)) if is_equal_approx(r, roundf(r)) else str(r)


func refresh(message: String = "") -> void:
	if state == null:
		return
	_clear(_wheel_bg_layer)
	_clear(_courses_layer)
	_clear(_left_wheels_layer)

	var level_now: int = int(state.auto_repair_level)
	var at_school: bool = (state.station == AutoRepair.STATION)
	var rects: Dictionary = _layout.get("rects", {})
	var levels_meta: Dictionary = rects.get("levels", {})

	var status_msg := message
	if status_msg.is_empty() and not at_school and level_now < AutoRepair.COURSES.size():
		status_msg = "需到同济大学站报名"
	_account_label.text = "当前站：%s  ·  余额 %s 度  ·  汽修 %d 级" % [state.station, _energy_str(state.account), level_now]
	_status_label.text = status_msg
	if home != null:
		home.status = _status_label

	var tex_card_active := _tex("card_active.png")
	var tex_card_locked := _tex("card_locked.png")
	var tex_circle := _tex("action_circle.png")
	var tex_thumb := _tex("thumb_icon.png")
	var card_active_sz := Vector2(rects.card_active_size[0], rects.card_active_size[1])
	var card_locked_sz := Vector2(rects.card_locked_size[0], rects.card_locked_size[1])
	var circle_sz := Vector2(rects.action_circle_size[0], rects.action_circle_size[1])
	var thumb_rect := _rect_from(rects.thumb_icon_offset_in_circle)

	for idx in range(AutoRepair.COURSES.size()):
		var lvl := idx + 1
		var course: Dictionary = AutoRepair.COURSES[idx]
		var meta: Dictionary = levels_meta.get(str(lvl), {})
		var learned := (lvl <= level_now)
		var available := (lvl == level_now + 1)
		var locked := (not learned and not available)

		# Background perspective wheel
		var wb_rect := _rect_from(meta.wheel_bg_rect)
		var wb := TextureRect.new()
		wb.name = "WheelBg_%d" % lvl
		wb.texture = _tex("wheel_bg_%d.png" % idx)
		wb.position = wb_rect.position
		wb.size = wb_rect.size
		wb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wb.stretch_mode = TextureRect.STRETCH_SCALE
		wb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wb.modulate = Color(1, 1, 1, 0.30 if locked else 1.0)
		_wheel_bg_layer.add_child(wb)

		# Course card background
		var card_tex := tex_card_locked if locked else tex_card_active
		var card_pos := Vector2(meta.card_locked_pos[0], meta.card_locked_pos[1]) if locked else Vector2(meta.card_active_pos[0], meta.card_active_pos[1])
		var card_sz := card_locked_sz if locked else card_active_sz

		var card := TextureRect.new()
		card.name = "CourseCard_%d" % lvl
		card.texture = card_tex
		card.position = card_pos
		card.size = card_sz
		card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.stretch_mode = TextureRect.STRETCH_SCALE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_courses_layer.add_child(card)

		# Main title inside dark parallelogram namebox
		var nb_main := _rect_from(meta.namebox_main)
		var title_lbl := Label.new()
		title_lbl.name = "CourseTitle_%d" % lvl
		title_lbl.position = nb_main.position + Vector2(20, 0)
		title_lbl.size = nb_main.size - Vector2(40, 0)
		title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.add_theme_font_override("font", _f_course_med_48)
		title_lbl.add_theme_font_size_override("font_size", 48)
		title_lbl.add_theme_color_override("font_color", COLOR_LOCKED_TEXT if locked else COLOR_TITLE_LIGHT)
		title_lbl.text = "需学会上一级课程" if locked else ("%s课程：%s" % [LEVEL_NAMES[idx], course.name])
		_courses_layer.add_child(title_lbl)

		# Right badge inside reddish-brown namebox (offset past overlapping dark slant)
		var nb_badge := _rect_from(meta.namebox_badge)
		var badge_lbl := Label.new()
		badge_lbl.name = "CourseBadge_%d" % lvl
		badge_lbl.position = nb_badge.position + Vector2(28, -4)
		badge_lbl.size = nb_badge.size - Vector2(36, 0)
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.add_theme_font_override("font", _f_badge_med_36)
		badge_lbl.add_theme_font_size_override("font_size", 36)
		badge_lbl.add_theme_color_override("font_color", COLOR_TITLE_LIGHT)
		if learned:
			badge_lbl.text = "已学会"
		elif available:
			badge_lbl.text = "%d度" % int(course.fee)
		else:
			badge_lbl.text = ""
		_courses_layer.add_child(badge_lbl)

		# Parts header + parts list
		var ph := Vector2(meta.parts_header_pos[0], meta.parts_header_pos[1])
		var pl := Vector2(meta.parts_list_pos[0], meta.parts_list_pos[1])
		var header_lbl := Label.new()
		header_lbl.position = ph - Vector2(0, 6)
		header_lbl.size = Vector2(560, 50)
		header_lbl.text = "已学会拆装：" if learned else "可学会拆装物品："
		header_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header_lbl.add_theme_font_override("font", _f_body_reg_36)
		header_lbl.add_theme_font_size_override("font_size", 36)
		header_lbl.add_theme_color_override("font_color", Color(COLOR_INK, 0.72 if locked else 1.0))
		_courses_layer.add_child(header_lbl)

		var parts_lbl := Label.new()
		parts_lbl.position = pl - Vector2(0, 6)
		parts_lbl.size = Vector2(600, 52)
		parts_lbl.text = AutoRepair.course_parts(course)
		parts_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parts_lbl.add_theme_font_override("font", _f_body_reg_36)
		parts_lbl.add_theme_font_size_override("font_size", 36)
		parts_lbl.add_theme_color_override("font_color", Color(COLOR_INK, 0.72 if locked else 1.0))
		_courses_layer.add_child(parts_lbl)

		# Right action circle: learned -> thumb, available -> 报名！, locked -> hidden
		if not locked:
			var cpos := Vector2(meta.circle_pos[0], meta.circle_pos[1])
			var c_rect := _rect_from(meta.circle_rect)
			var circle_bg := TextureRect.new()
			circle_bg.name = "CircleBg_%d" % lvl
			circle_bg.texture = tex_circle
			circle_bg.position = cpos
			circle_bg.size = circle_sz
			circle_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			circle_bg.stretch_mode = TextureRect.STRETCH_SCALE
			circle_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_courses_layer.add_child(circle_bg)

			if learned:
				var thumb := TextureRect.new()
				thumb.name = "ThumbIcon_%d" % lvl
				thumb.texture = tex_thumb
				thumb.position = cpos + thumb_rect.position
				thumb.size = thumb_rect.size
				thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_courses_layer.add_child(thumb)
			elif available:
				var can_pay: bool = state.account >= float(course.fee)
				var enabled: bool = at_school and can_pay
				circle_bg.modulate = Color(1, 1, 1, 1.0 if enabled else 0.55)
				var enroll_btn := Button.new()
				enroll_btn.name = "EnrollBtn_%d" % lvl
				enroll_btn.position = c_rect.position
				enroll_btn.size = c_rect.size
				enroll_btn.text = "报名！"
				enroll_btn.flat = true
				enroll_btn.focus_mode = Control.FOCUS_NONE
				enroll_btn.disabled = not enabled
				enroll_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_FORBIDDEN
				enroll_btn.tooltip_text = "报名课程（%d度）" % int(course.fee) if enabled else ("需到同济大学站报名" if not at_school else "账户余额不足")
				enroll_btn.add_theme_font_override("font", _f_cta_bold_48)
				enroll_btn.add_theme_font_size_override("font_size", 48)
				enroll_btn.add_theme_color_override("font_color", COLOR_TITLE_LIGHT)
				enroll_btn.add_theme_color_override("font_hover_color", Color.WHITE)
				enroll_btn.add_theme_color_override("font_disabled_color", Color(COLOR_TITLE_LIGHT, 0.7))
				var empty := StyleBoxEmpty.new()
				enroll_btn.add_theme_stylebox_override("normal", empty)
				enroll_btn.add_theme_stylebox_override("disabled", empty)
				var hover := StyleBoxFlat.new()
				hover.bg_color = Color(1, 1, 1, 0.14)
				hover.set_corner_radius_all(80)
				enroll_btn.add_theme_stylebox_override("hover", hover)
				enroll_btn.add_theme_stylebox_override("pressed", hover)
				enroll_btn.pressed.connect(func():
					enroll_requested.emit(lvl)
				)
				_courses_layer.add_child(enroll_btn)

	# Left-side dynamic wheels & axle connectors
	var left_wheels: Dictionary = rects.get("left_wheels", {})
	var conn_rects: Dictionary = rects.get("wheel_connectors", {})

	if level_now >= 1 and conn_rects.has("12"):
		_add_tex(_left_wheels_layer, "WheelConnect_12", "wheel_connect_12.png", _rect_from(conn_rects["12"]))
	if level_now >= 2 and conn_rects.has("23"):
		_add_tex(_left_wheels_layer, "WheelConnect_23", "wheel_connect_23.png", _rect_from(conn_rects["23"]))
	if level_now >= 1 and left_wheels.has("l1"):
		_add_tex(_left_wheels_layer, "WheelLeft_1", "wheel_l1.png", _rect_from(left_wheels["l1"]))
	if level_now >= 2 and left_wheels.has("l2"):
		_add_tex(_left_wheels_layer, "WheelLeft_2", "wheel_l2.png", _rect_from(left_wheels["l2"]))
	if level_now >= 3 and left_wheels.has("l3"):
		_add_tex(_left_wheels_layer, "WheelLeft_3", "wheel_l3.png", _rect_from(left_wheels["l3"]))


func _add_tex(parent: Control, node_name: String, fname: String, r: Rect2) -> TextureRect:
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
