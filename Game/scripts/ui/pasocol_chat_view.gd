extends Control
## In-panel interactive chat view rendered inside ContactPanel (768x1800 @ 4K SubViewport).

signal back_requested
signal close_requested
signal advance_requested
signal choice_requested(index: int)
signal resend_requested
signal add_contact_requested(contact_name: String)

const COLOR_TITLE := Color("ced4d5")
const COLOR_INK := Color("342743")
const COLOR_MUTED := Color("696075")
const COLOR_WHITE := Color("ffffff")
const COLOR_SLATE := Color("7d87a4")
const COLOR_GOLD := Color("f2b84c")
const COLOR_GOLD_BG := Color("ffe9ad")
const COLOR_GOLD_BORDER := Color("dfa942")
const COLOR_OTHER_BG := Color("eef0f6")
const COLOR_OTHER_BORDER := Color("c6cddc")
const COLOR_RED := Color("d6453a")
const COLOR_RED_BG := Color("fce8e6")
const COLOR_RED_BORDER := Color("dc857c")
const COLOR_RED_TEXT := Color("8c2d25")
const COLOR_GREEN_BG := Color("e6f3ea")
const COLOR_GREEN_BORDER := Color("76b587")
const COLOR_GREEN_TEXT := Color("255a34")
const COLOR_TERRA := Color("8a4f4c")

const AVATAR_META := {
	"xiao_a": {"name": "小A", "initial": "A", "color": Color("2a2950")},
	"xinru": {"name": "心如止水", "initial": "水", "color": Color("bfa98f")},
}

var _f_bold_42: FontVariation
var _f_bold_32: FontVariation
var _f_med_30: FontVariation
var _f_med_26: FontVariation
var _f_reg_28: FontVariation
var _f_reg_23: FontVariation

var _back_btn: Button
var _title_lbl: Label
var _status_lbl: Label
var _balance_pill: PanelContainer
var _balance_lbl: Label
var _avatar_box: PanelContainer
var _avatar_lbl: Label
var _scroll: ScrollContainer
var _msg_list: VBoxContainer
var _footer: Panel
var _footer_hint: Label
var _footer_btn: Button

var _contact_id := ""
var _balance := 0
var _entries: Array = []
var _waiting_action := "" # "", "stream", "resend", "add_contact", "done"
var _can_resend := false
var _added_contacts: Array[String] = []
var _action_pulse_nodes: Array[CanvasItem] = []
var _pulse_time := 0.0
var _auto_timer := 0.0
var _auto_active := false
var _scroll_dirty := 0
var _choice_labels: Array[String] = []


func _ready() -> void:
	_ensure_fonts()
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	size = Vector2(768, 1800)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _ensure_fonts() -> void:
	if _f_bold_42 != null:
		return
	var bold := load("res://assets/fonts/NotoSansSC-Bold.ttf") as Font
	var med := load("res://assets/fonts/NotoSansSC-Medium.ttf") as Font
	var reg := load("res://assets/fonts/NotoSansSC-Regular.ttf") as Font
	_f_bold_42 = _make_font(bold, 3)
	_f_bold_32 = _make_font(bold, 2)
	_f_med_30 = _make_font(med, 2)
	_f_med_26 = _make_font(med, 1)
	_f_reg_28 = _make_font(reg, 1)
	_f_reg_23 = _make_font(reg, 1)


func _make_font(base: Font, tracking: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = tracking
	return fv


func _style_box(bg: Color, border: Color = Color.TRANSPARENT, bw: int = 0, radius: int = 12, pad_x: int = 18, pad_y: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_ui() -> void:
	# Header controls sit over ContactPanel's native slate-blue top bar (y=0..178)
	_back_btn = Button.new()
	_back_btn.name = "ChatBackBtn"
	_back_btn.text = "‹ 联系人"
	_back_btn.position = Vector2(20, 22)
	_back_btn.size = Vector2(158, 58)
	_back_btn.focus_mode = Control.FOCUS_NONE
	_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_btn.add_theme_font_override("font", _f_med_26)
	_back_btn.add_theme_font_size_override("font_size", 26)
	_back_btn.add_theme_color_override("font_color", COLOR_WHITE)
	_back_btn.add_theme_stylebox_override("normal", _style_box(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.30), 2, 10, 10, 6))
	_back_btn.add_theme_stylebox_override("hover", _style_box(Color(1, 1, 1, 0.26), COLOR_GOLD, 2, 10, 10, 6))
	_back_btn.add_theme_stylebox_override("pressed", _style_box(Color(0, 0, 0, 0.18), COLOR_GOLD, 2, 10, 10, 6))
	_back_btn.pressed.connect(func(): back_requested.emit())
	add_child(_back_btn)

	_title_lbl = Label.new()
	_title_lbl.name = "ChatTitle"
	_title_lbl.position = Vector2(194, 18)
	_title_lbl.size = Vector2(396, 66)
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_override("font", _f_bold_42)
	_title_lbl.add_theme_font_size_override("font_size", 42)
	_title_lbl.add_theme_color_override("font_color", COLOR_WHITE)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_lbl)

	_status_lbl = Label.new()
	_status_lbl.name = "ChatStatus"
	_status_lbl.position = Vector2(24, 114)
	_status_lbl.size = Vector2(280, 44)
	_status_lbl.text = "本地通讯 · 已连接"
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_override("font", _f_reg_23)
	_status_lbl.add_theme_font_size_override("font_size", 23)
	_status_lbl.add_theme_color_override("font_color", Color("e4e8ef"))
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_lbl)

	_balance_pill = PanelContainer.new()
	_balance_pill.name = "BalancePill"
	_balance_pill.position = Vector2(328, 108)
	_balance_pill.size = Vector2(262, 52)
	_balance_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balance_pill.add_theme_stylebox_override("panel", _style_box(Color("3b425c"), Color("9aa5c4"), 2, 12, 16, 6))
	add_child(_balance_pill)

	_balance_lbl = Label.new()
	_balance_lbl.name = "BalanceLabel"
	_balance_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_balance_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_balance_lbl.add_theme_font_override("font", _f_med_26)
	_balance_lbl.add_theme_font_size_override("font_size", 24)
	_balance_lbl.add_theme_color_override("font_color", COLOR_TITLE)
	_balance_pill.add_child(_balance_lbl)

	# Occupy the top-right white rounded square in contact_panel.png cleanly
	_avatar_box = PanelContainer.new()
	_avatar_box.name = "ChatHeaderAvatar"
	_avatar_box.position = Vector2(616, 23)
	_avatar_box.size = Vector2(120, 120)
	_avatar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_avatar_box)

	_avatar_lbl = Label.new()
	_avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_avatar_lbl.add_theme_font_override("font", _f_bold_42)
	_avatar_lbl.add_theme_font_size_override("font_size", 54)
	_avatar_lbl.add_theme_color_override("font_color", COLOR_WHITE)
	_avatar_box.add_child(_avatar_lbl)

	# Clean frosted white backing behind the message stream so desktop art doesn't bleed through
	var stream_bg := ColorRect.new()
	stream_bg.name = "StreamBacking"
	stream_bg.position = Vector2(4, 180)
	stream_bg.size = Vector2(760, 1432)
	stream_bg.color = Color(0.985, 0.987, 0.992, 0.96)
	stream_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stream_bg)

	# Scrollable message stream
	_scroll = ScrollContainer.new()
	_scroll.name = "ChatScroll"
	_scroll.position = Vector2(10, 184)
	_scroll.size = Vector2(748, 1424)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = false
	_scroll.gui_input.connect(_on_stream_gui_input)
	add_child(_scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 32)
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(pad)

	_msg_list = VBoxContainer.new()
	_msg_list.name = "MessageList"
	_msg_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg_list.add_theme_constant_override("separation", 22)
	_msg_list.mouse_filter = Control.MOUSE_FILTER_PASS
	pad.add_child(_msg_list)

	# Bottom action bar
	_footer = Panel.new()
	_footer.name = "ChatFooter"
	_footer.position = Vector2(4, 1612)
	_footer.size = Vector2(760, 164)
	var foot_sb := _style_box(Color("edf0f5"), Color("c3cad8"), 0, 0, 0, 0)
	foot_sb.border_width_top = 3
	_footer.add_theme_stylebox_override("panel", foot_sb)
	add_child(_footer)

	_footer_hint = Label.new()
	_footer_hint.name = "FooterHint"
	_footer_hint.position = Vector2(28, 22)
	_footer_hint.size = Vector2(704, 40)
	_footer_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer_hint.add_theme_font_override("font", _f_reg_23)
	_footer_hint.add_theme_font_size_override("font_size", 24)
	_footer_hint.add_theme_color_override("font_color", COLOR_MUTED)
	_footer.add_child(_footer_hint)

	_footer_btn = Button.new()
	_footer_btn.name = "FooterActionBtn"
	_footer_btn.position = Vector2(28, 70)
	_footer_btn.size = Vector2(704, 72)
	_footer_btn.focus_mode = Control.FOCUS_NONE
	_footer_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_footer_btn.add_theme_font_override("font", _f_bold_32)
	_footer_btn.add_theme_font_size_override("font_size", 32)
	_footer_btn.pressed.connect(_on_footer_btn_pressed)
	_footer.add_child(_footer_btn)


func set_conversation(contact_id: String, entries: Array, balance: int, waiting_action: String, can_resend: bool, added_contacts: Array, choice_labels: Array = []) -> void:
	_contact_id = contact_id
	_entries = entries
	_balance = balance
	_waiting_action = waiting_action
	_can_resend = can_resend
	_added_contacts.clear()
	for c in added_contacts:
		_added_contacts.append(str(c))
	_choice_labels.clear()
	for l in choice_labels:
		_choice_labels.append(str(l))

	var meta: Dictionary = AVATAR_META.get(contact_id, {"name": contact_id, "initial": "?", "color": COLOR_SLATE})
	_title_lbl.text = str(meta.name)
	_avatar_box.add_theme_stylebox_override("panel", _style_box(meta.color, Color(1, 1, 1, 0.35), 2, 16, 0, 0))
	_avatar_lbl.text = str(meta.initial)
	_update_balance_ui()
	_render_messages()
	_update_footer()

	_auto_active = (waiting_action == "stream")
	_auto_timer = 0.0
	_scroll_dirty = 2


func update_balance(balance: int, highlight: bool = false) -> void:
	_balance = balance
	_update_balance_ui()
	if highlight and is_inside_tree():
		var tw := create_tween()
		_balance_pill.pivot_offset = _balance_pill.size * 0.5
		tw.tween_property(_balance_pill, "scale", Vector2(1.12, 1.12), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_balance_pill, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _update_balance_ui() -> void:
	_balance_lbl.text = "通讯余额 %d kWh" % _balance
	if _balance > 0:
		_balance_pill.add_theme_stylebox_override("panel", _style_box(Color("3c5942"), Color("9de0ae"), 2, 12, 16, 6))
		_balance_lbl.add_theme_color_override("font_color", Color("eafff0"))
	else:
		_balance_pill.add_theme_stylebox_override("panel", _style_box(Color("3f455e"), Color("9aa5c4"), 2, 12, 16, 6))
		_balance_lbl.add_theme_color_override("font_color", COLOR_TITLE)


func _render_messages() -> void:
	_action_pulse_nodes.clear()
	for child in _msg_list.get_children():
		_msg_list.remove_child(child)
		child.queue_free()

	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		var kind := str(entry.get("kind", "msg"))
		if kind == "sys":
			_msg_list.add_child(_build_system_notice(str(entry.get("text", ""))))
		elif kind == "card":
			_msg_list.add_child(_build_contact_card(entry))
		else:
			_msg_list.add_child(_build_bubble_row(entry))


func _build_bubble_row(entry: Dictionary) -> Control:
	var side := str(entry.get("side", "other"))
	var is_self := side == "self"
	var text := str(entry.get("text", ""))
	var is_failed := bool(entry.get("failed", false))
	var resent := bool(entry.get("resent", false))

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_END if is_self else BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_PASS

	if not is_self:
		var meta: Dictionary = AVATAR_META.get(_contact_id, {"initial": "?", "color": COLOR_SLATE})
		var av := PanelContainer.new()
		av.custom_minimum_size = Vector2(64, 64)
		av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		av.add_theme_stylebox_override("panel", _style_box(meta.color, Color.TRANSPARENT, 0, 12, 0, 0))
		var av_lbl := Label.new()
		av_lbl.text = str(meta.initial)
		av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		av_lbl.add_theme_font_override("font", _f_bold_32)
		av_lbl.add_theme_font_size_override("font_size", 32)
		av_lbl.add_theme_color_override("font_color", COLOR_WHITE)
		av.add_child(av_lbl)
		row.add_child(av)
	else:
		# Spacer keeps self bubbles aligned right cleanly
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(spacer)

		if is_failed:
			var fail_btn := Button.new()
			fail_btn.name = "FailedResendIcon"
			fail_btn.text = "!"
			fail_btn.custom_minimum_size = Vector2(54, 54)
			fail_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			fail_btn.focus_mode = Control.FOCUS_NONE
			fail_btn.disabled = not _can_resend
			fail_btn.tooltip_text = "点击重新发送" if _can_resend else "通讯余额不足"
			fail_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _can_resend else Control.CURSOR_ARROW
			var nb := _style_box(COLOR_RED, Color("ffe2dd"), 3, 27, 0, 0)
			var hb := _style_box(Color("ef5a4e"), COLOR_GOLD, 3, 27, 0, 0)
			var db := _style_box(Color("c95e56"), Color("f0b7b2"), 2, 27, 0, 0)
			fail_btn.add_theme_stylebox_override("normal", nb)
			fail_btn.add_theme_stylebox_override("hover", hb)
			fail_btn.add_theme_stylebox_override("pressed", hb)
			fail_btn.add_theme_stylebox_override("disabled", db)
			fail_btn.add_theme_font_override("font", _f_bold_32)
			fail_btn.add_theme_font_size_override("font_size", 32)
			fail_btn.add_theme_color_override("font_color", COLOR_WHITE)
			fail_btn.add_theme_color_override("font_disabled_color", COLOR_WHITE)
			fail_btn.pressed.connect(func(): resend_requested.emit())
			row.add_child(fail_btn)
			if _can_resend:
				_action_pulse_nodes.append(fail_btn)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(col)

	var bubble := PanelContainer.new()
	var sb := _style_box(
		COLOR_GOLD_BG if is_self else COLOR_OTHER_BG,
		(COLOR_RED if is_failed else COLOR_GOLD_BORDER) if is_self else COLOR_OTHER_BORDER,
		2, 18, 22, 16
	)
	if is_self:
		sb.corner_radius_top_right = 4
	else:
		sb.corner_radius_top_left = 4
	bubble.add_theme_stylebox_override("panel", sb)
	bubble.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(bubble)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _f_reg_28)
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", COLOR_INK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Only wrap when text exceeds max bubble width
	var text_w := _f_reg_28.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	if text_w > 460.0:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(460, 0)
	bubble.add_child(lbl)

	if is_self and resent:
		var tag := Label.new()
		tag.text = "已重新发送 · -1 kWh"
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tag.add_theme_font_override("font", _f_reg_23)
		tag.add_theme_font_size_override("font_size", 18)
		tag.add_theme_color_override("font_color", COLOR_MUTED)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(tag)

	if not is_self:
		var right_spacer := Control.new()
		right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(right_spacer)

	return row


func _build_system_notice(text: String) -> Control:
	var wrap := CenterContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := Color("e9ecf2")
	var bd := Color("bcc4d4")
	var fg := Color("4e485f")
	if text.contains("发送失败") or text.contains("余额不足"):
		bg = COLOR_RED_BG
		bd = COLOR_RED_BORDER
		fg = COLOR_RED_TEXT
	elif text.contains("充值"):
		bg = COLOR_GREEN_BG
		bd = COLOR_GREEN_BORDER
		fg = COLOR_GREEN_TEXT
	elif text.contains("新增待办"):
		bg = Color("fff5dc")
		bd = COLOR_GOLD_BORDER
		fg = Color("6b4c11")

	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _style_box(bg, bd, 2, 12, 22, 12))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(pill)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", _f_med_26)
	lbl.add_theme_font_size_override("font_size", 23)
	lbl.add_theme_color_override("font_color", fg)
	var text_w := _f_med_26.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	if text_w > 560.0:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(560, 0)
	pill.add_child(lbl)
	return wrap


func _build_contact_card(entry: Dictionary) -> Control:
	var target_name := str(entry.get("card_name", "心如止水"))
	var is_added := target_name in _added_contacts
	var wrap := CenterContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.mouse_filter = Control.MOUSE_FILTER_PASS

	var card := PanelContainer.new()
	card.name = "RecommendCard"
	card.custom_minimum_size = Vector2(616, 0)
	var sb := _style_box(Color("faf7f2"), Color("d7cab2"), 2, 14, 24, 20)
	sb.border_width_left = 8
	sb.border_color = COLOR_TERRA if not is_added else Color("9ea89f")
	card.add_theme_stylebox_override("panel", sb)
	wrap.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	var hdr := Label.new()
	hdr.text = "小A 向您推荐了联系人"
	hdr.add_theme_font_override("font", _f_reg_23)
	hdr.add_theme_font_size_override("font_size", 21)
	hdr.add_theme_color_override("font_color", COLOR_MUTED)
	v.add_child(hdr)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	v.add_child(line)

	var av := PanelContainer.new()
	av.custom_minimum_size = Vector2(78, 78)
	av.add_theme_stylebox_override("panel", _style_box(Color("bfa98f"), Color.TRANSPARENT, 0, 14, 0, 0))
	var av_lbl := Label.new()
	av_lbl.text = "水"
	av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_lbl.add_theme_font_override("font", _f_bold_32)
	av_lbl.add_theme_font_size_override("font_size", 40)
	av_lbl.add_theme_color_override("font_color", COLOR_WHITE)
	av.add_child(av_lbl)
	line.add_child(av)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(info)

	var nm := Label.new()
	nm.text = target_name
	nm.add_theme_font_override("font", _f_bold_32)
	nm.add_theme_font_size_override("font_size", 32)
	nm.add_theme_color_override("font_color", COLOR_INK)
	info.add_child(nm)

	var desc := Label.new()
	desc.text = "回收委托人 · 抚顺路站"
	desc.add_theme_font_override("font", _f_reg_23)
	desc.add_theme_font_size_override("font_size", 21)
	desc.add_theme_color_override("font_color", COLOR_MUTED)
	info.add_child(desc)

	var btn := Button.new()
	btn.name = "AddContactCardBtn"
	btn.text = "已添加" if is_added else "添加联系人"
	btn.custom_minimum_size = Vector2(180, 62)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = is_added or _waiting_action != "add_contact"
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if btn.disabled else Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", _f_med_26)
	btn.add_theme_font_size_override("font_size", 25)
	if is_added:
		btn.add_theme_stylebox_override("disabled", _style_box(Color("dde2dd"), Color("b6c0b8"), 2, 10, 14, 8))
		btn.add_theme_color_override("font_disabled_color", Color("5c6b5f"))
	else:
		btn.add_theme_stylebox_override("normal", _style_box(COLOR_TERRA, Color("b97974"), 2, 10, 14, 8))
		btn.add_theme_stylebox_override("hover", _style_box(Color("a35f5b"), COLOR_GOLD, 2, 10, 14, 8))
		btn.add_theme_stylebox_override("pressed", _style_box(Color("73413e"), COLOR_GOLD, 2, 10, 14, 8))
		btn.add_theme_color_override("font_color", COLOR_WHITE)
		btn.pressed.connect(func(): add_contact_requested.emit(target_name))
		if _waiting_action == "add_contact":
			_action_pulse_nodes.append(btn)
	line.add_child(btn)
	return wrap


func _update_footer() -> void:
	if _waiting_action == "choice":
		for index in _choice_labels.size():
			var choice := Button.new()
			choice.text = _choice_labels[index]
			choice.custom_minimum_size.y = 58
			choice.pressed.connect(func(): choice_requested.emit(index))
			_msg_list.add_child(choice)
	match _waiting_action:
		"choice":
			_footer_hint.text = "请选择回复"
			_footer_btn.text = "等待选择"
			_footer_btn.disabled = true
		"stream":
			_footer_hint.text = "正在接收消息 · 点击聊天区或空格加速"
			_footer_btn.text = "继续"
			_footer_btn.disabled = false
			_footer_btn.add_theme_stylebox_override("normal", _style_box(Color("3f4660"), Color("8e99b8"), 2, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("hover", _style_box(Color("505978"), COLOR_GOLD, 2, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("pressed", _style_box(Color("31364a"), COLOR_GOLD, 2, 12, 16, 10))
			_footer_btn.add_theme_color_override("font_color", COLOR_WHITE)
		"resend":
			_footer_hint.text = "已收到 1 kWh 充值 · 请点击「重新发送」或红色 !"
			_footer_btn.text = _choice_labels[0] if not _choice_labels.is_empty() else "重新发送"
			_footer_btn.disabled = not _can_resend
			_footer_btn.add_theme_stylebox_override("normal", _style_box(COLOR_GOLD, Color("9a6f1b"), 3, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("hover", _style_box(Color("ffce6b"), Color("9a6f1b"), 3, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("pressed", _style_box(Color("dda236"), Color("785512"), 3, 12, 16, 10))
			_footer_btn.add_theme_color_override("font_color", COLOR_INK)
			_action_pulse_nodes.append(_footer_btn)
		"add_contact":
			_footer_hint.text = "小A 推荐了联系人「心如止水」"
			_footer_btn.text = _choice_labels[0] if not _choice_labels.is_empty() else "添加「心如止水」"
			_footer_btn.disabled = false
			_footer_btn.add_theme_stylebox_override("normal", _style_box(COLOR_TERRA, Color("c48580"), 3, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("hover", _style_box(Color("a35f5b"), COLOR_GOLD, 3, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("pressed", _style_box(Color("73413e"), COLOR_GOLD, 3, 12, 16, 10))
			_footer_btn.add_theme_color_override("font_color", COLOR_WHITE)
			_action_pulse_nodes.append(_footer_btn)
		_:
			_footer_hint.text = "暂无新消息 · 可向上滑动回看历史记录"
			_footer_btn.text = "关闭消息窗口"
			_footer_btn.disabled = false
			_footer_btn.add_theme_stylebox_override("normal", _style_box(Color("d7dce6"), Color("adb6c9"), 2, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("hover", _style_box(Color("c6cddb"), COLOR_INK, 2, 12, 16, 10))
			_footer_btn.add_theme_stylebox_override("pressed", _style_box(Color("b6bfd1"), COLOR_INK, 2, 12, 16, 10))
			_footer_btn.add_theme_color_override("font_color", COLOR_INK)


func _on_footer_btn_pressed() -> void:
	match _waiting_action:
		"stream":
			_auto_timer = 0.0
			advance_requested.emit()
		"resend":
			resend_requested.emit()
		"add_contact":
			add_contact_requested.emit("心如止水")
		_:
			close_requested.emit()


func _on_stream_gui_input(ev: InputEvent) -> void:
	if _waiting_action != "stream":
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		_auto_timer = 0.0
		advance_requested.emit()


func _process(delta: float) -> void:
	if _scroll_dirty > 0:
		_scroll_dirty -= 1
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	if not is_visible_in_tree():
		return
	if _auto_active and _waiting_action == "stream":
		_auto_timer += delta
		if _auto_timer >= 0.72:
			_auto_timer = 0.0
			advance_requested.emit()
	if not _action_pulse_nodes.is_empty():
		_pulse_time += delta
		var a := 0.84 + 0.16 * sin(_pulse_time * 5.0)
		for node in _action_pulse_nodes:
			if is_instance_valid(node):
				node.modulate.a = a
