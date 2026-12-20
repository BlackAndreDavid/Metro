extends Control

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## PSD-faithful 3840x2160 pasocol desktop rendered inside a SubViewport so font sizes and tracking match Photoshop 1:1.

const Quests = preload("res://scripts/core/quest_system.gd")
const Helper = preload("res://scripts/ui/psd_ui_helper.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const ChatView = preload("res://scripts/ui/pasocol_chat_view.gd")

signal open_map_requested
signal install_requested
signal back_requested
signal chat_contact_opened(contact_id: String)
signal chat_advance_requested
signal chat_resend_requested
signal chat_add_contact_requested(contact_name: String)
signal chat_closed

const PSD_LAYOUT_PATH := "res://content/pasocol_psd_layout.json"
const MAP_LAYOUT_PATH := "res://content/metro_psd_layout.json"
const MINIMAP_META_PATH := "res://content/pasocol_minimap_meta.json"
const Motion = preload("res://scripts/ui/ui_motion.gd")
const JuicyFX = preload("res://scripts/ui/juicy_button_fx.gd")

const COLOR_TITLE := Color("ced4d5")
const COLOR_INK := Color("342743")
const COLOR_WHITE := Color("ffffff")

const MINI_MAP_SCALE := 0.56

var state: RefCounted
var _f_bold_100: FontVariation
var _f_med_100_36: FontVariation
var _f_med_100_24: FontVariation
var _f_reg_50: FontVariation

var _todo_panel: Control
var _contact_panel: Control
var _todo_rows_box: Control
var _todo_dot: TextureRect
var _contact_dot: TextureRect
var _unread_label: Label
var _unread_dot: TextureRect
var _contact_detail_title: Label
var _contact_detail_body: Label
var _contact_title: Label
var _contact_rows_box: Control
var _chat_view: Control
var _active_chat_id := ""
var _story_ref: Node
var _mini_map_world: Node2D
var _mini_map_header: Label

var _todo_items: Array[Dictionary] = []
var _contacts: Array[Dictionary] = []
var _selected_contact := -1


func _ready() -> void:
	_ensure_fonts()
	var back_btn := $BackButton as Button
	_style_back_button(back_btn)
	back_btn.pressed.connect(func(): back_requested.emit())

	var root3840 := $DesktopViewportContainer/DesktopViewport/Root3840
	_todo_panel = root3840.get_node("TodoPanel")
	_contact_panel = root3840.get_node("ContactPanel")
	_todo_rows_box = _todo_panel.get_node("TodoRows")
	var todo_icon := root3840.get_node("TodoIconBtn") as TextureButton
	_todo_dot = TextureRect.new()
	_todo_dot.name = "QuestUnread"
	_todo_dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_todo_dot.texture = load("res://assets/textures/ui_pasocol/unread_dot.png")
	_todo_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_todo_dot.position = Vector2(todo_icon.size.x - 44, 0)
	_todo_dot.size = Vector2(45,45)
	_todo_dot.hide()
	todo_icon.add_child(_todo_dot)
	var contact_icon := root3840.get_node("ContactIconBtn") as TextureButton
	_contact_dot = TextureRect.new()
	_contact_dot.name = "ContactUnread"
	_contact_dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_contact_dot.texture = load("res://assets/textures/ui_pasocol/unread_dot.png")
	_contact_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contact_dot.position = Vector2(contact_icon.size.x - 44, 0)
	_contact_dot.size = Vector2(45, 45)
	_contact_dot.hide()
	contact_icon.add_child(_contact_dot)
	_contact_title = _contact_panel.get_node("ContactTitle")
	_contact_rows_box = _contact_panel.get_node("ContactRows")
	_unread_label = _contact_panel.get_node("UnreadLabel")
	_unread_dot = _contact_panel.get_node("UnreadDot")
	_contact_detail_title = _contact_panel.get_node("DetailTitle")
	_contact_detail_body = _contact_panel.get_node("DetailBody")
	_chat_view = ChatView.new()
	_chat_view.name = "ChatView"
	_chat_view.visible = false
	_chat_view.back_requested.connect(_exit_chat_view)
	_chat_view.close_requested.connect(_close_contact_and_notify)
	_chat_view.advance_requested.connect(func(): chat_advance_requested.emit())
	_chat_view.resend_requested.connect(func(): chat_resend_requested.emit())
	_chat_view.add_contact_requested.connect(func(nm: String): chat_add_contact_requested.emit(nm))
	_contact_panel.add_child(_chat_view)
	_mini_map_world = root3840.get_node("MapMiniWidget/MapClip/MiniMapWorld")
	_mini_map_header = root3840.get_node("MapMiniWidget/MapHeaderLabel")

	# Default state: TodoPanel & ContactPanel collapsed; MapMiniWidget visible
	_todo_panel.visible = false
	_contact_panel.visible = false
	root3840.get_node("MapMiniWidget").visible = true

	_apply_psd_fonts(root3840)

	JuicyFX.bind(root3840.get_node("TodoIconBtn"), [root3840.get_node("TodoIconBtn"), root3840.get_node("TodoIconLabel")], 10.0, 1.07, 1.14)
	JuicyFX.bind(root3840.get_node("ContactIconBtn"), [root3840.get_node("ContactIconBtn"), root3840.get_node("ContactIconLabel")], 10.0, 1.07, 1.14)
	JuicyFX.bind(root3840.get_node("MapIconBtn"), [root3840.get_node("MapIconBtn"), root3840.get_node("MapIconLabel")], 10.0, 1.07, 1.14)
	JuicyFX.bind(back_btn, [back_btn], 3.0, 1.06, 1.14)
	root3840.get_node("TodoIconBtn").pressed.connect(_toggle_todo)
	root3840.get_node("ContactIconBtn").pressed.connect(_toggle_contact)
	root3840.get_node("MapIconBtn").pressed.connect(func(): open_map_requested.emit())
	var map_hit := root3840.get_node("MapMiniWidget/MapHitBtn") as Button
	JuicyFX.bind(map_hit, [root3840.get_node("MapMiniWidget")], 6.0, 1.02, 1.06)
	map_hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var map_hv := StyleBoxFlat.new()
	map_hv.bg_color = Color(1, 1, 1, 0.08)
	map_hv.border_color = Color(0.95, 0.72, 0.30, 0.75)
	map_hv.set_border_width_all(3)
	map_hit.add_theme_stylebox_override("hover", map_hv)
	map_hit.add_theme_stylebox_override("pressed", map_hv)
	map_hit.pressed.connect(func(): open_map_requested.emit())


func setup(cabin_state: RefCounted, story_director: Node = null) -> void:
	if state != null and state.quest_progress_changed.is_connected(_build_todos):
		state.quest_progress_changed.disconnect(_build_todos)
	state = cabin_state
	if story_director != null:
		_story_ref = story_director
	state.quest_progress_changed.connect(_build_todos)
	if not is_node_ready():
		await ready
	_build_todos()
	if state.has_story("module"):
		$DesktopViewportContainer/DesktopViewport/Root3840/ContactIconLabel.text = "联系人" if state.has_story("online") else "安装通讯模块"
	_build_contacts()
	_update_contact_icon_dot()
	_build_mini_map()


func is_chat_open() -> bool:
	return _chat_view != null and _chat_view.visible


func _set_list_visible(show_list: bool) -> void:
	_contact_title.visible = show_list
	_unread_label.visible = show_list
	_unread_dot.visible = show_list and _count_unread() > 0
	_contact_rows_box.visible = show_list
	_contact_detail_title.visible = show_list
	_contact_detail_body.visible = show_list
	_chat_view.visible = not show_list


func _count_unread() -> int:
	var n := 0
	for c in _contacts:
		if bool(c.unread):
			n += 1
	return n


func _update_contact_icon_dot() -> void:
	if _contact_dot == null or state == null:
		return
	var show_dot := false
	if state.has_story("module") and not state.has_story("online"):
		show_dot = true
	elif state.has_story("online"):
		show_dot = _count_unread() > 0
	_contact_dot.visible = show_dot


func _exit_chat_view() -> void:
	_active_chat_id = ""
	_set_list_visible(true)
	_build_contacts()
	_update_contact_icon_dot()


func _close_contact_and_notify() -> void:
	_exit_chat_view()
	if _contact_panel.visible:
		Motion.pop_out_hide(_contact_panel, 24.0, 0.95, 0.14)
	chat_closed.emit()


func sync_chat_view(contact_id: String, waiting_action: String, choice_labels: Array = [], highlight_balance: bool = false) -> void:
	if not is_node_ready():
		return
	_active_chat_id = contact_id
	if not _contact_panel.visible:
		_contact_panel.visible = true
		Motion.pop_in(_contact_panel, 30.0, 0.94, 0.22)
	_set_list_visible(false)
	var entries: Array = _story_ref.get_chat_log(contact_id) if is_instance_valid(_story_ref) else []
	var balance: int = _story_ref.get_comm_balance() if is_instance_valid(_story_ref) else int(state.story.get("balance", 0))
	var added: Array = _story_ref.get_added_contacts() if is_instance_valid(_story_ref) else []
	var can_resend: bool = (waiting_action == "resend" and balance >= 1)
	_chat_view.set_conversation(contact_id, entries, balance, waiting_action, can_resend, added, choice_labels)
	if highlight_balance:
		_chat_view.update_balance(balance, true)
	_build_contacts()
	_update_contact_icon_dot()
	# Keep list hidden if actively in chat
	_set_list_visible(false)


func is_todo_open() -> bool:
	return _todo_panel != null and _todo_panel.visible


func is_contact_open() -> bool:
	return _contact_panel != null and _contact_panel.visible


func _toggle_todo() -> void:
	if _todo_panel.visible:
		Motion.pop_out_hide(_todo_panel, 24.0, 0.95, 0.14)
	else:
		_todo_panel.visible = true
		Quests.mark_seen(state)
		_todo_dot.hide()
		SoundEvents.play("pc_icon_open")
		Motion.pop_in(_todo_panel, 30.0, 0.94, 0.22)
		if not state.has_story("independent"):
			Motion.stagger_children(_todo_rows_box, 0.04, 16.0, 0.18)


func _toggle_contact() -> void:
	if state.has_story("module") and not state.has_story("online"):
		install_requested.emit()
		return
	if state.story.get("enabled",false) and not state.has_story("online"):
		$DesktopViewportContainer/DesktopViewport/Root3840/ContactIconLabel.text = "未安装通讯模块"
		return
	if _contact_panel.visible:
		if _chat_view.visible:
			_close_contact_and_notify()
		else:
			Motion.pop_out_hide(_contact_panel, 24.0, 0.95, 0.14)
			chat_closed.emit()
	else:
		_active_chat_id = ""
		_set_list_visible(true)
		_build_contacts()
		_contact_panel.visible = true
		SoundEvents.play("pc_icon_open")
		Motion.pop_in(_contact_panel, 30.0, 0.94, 0.22)
		Motion.stagger_children(_contact_panel.get_node("ContactRows"), 0.04, 16.0, 0.18)


func _ensure_fonts() -> void:
	if _f_bold_100 != null:
		return
	var bold_base := load("res://assets/fonts/NotoSansSC-Bold.ttf") as Font
	var med_base := load("res://assets/fonts/NotoSansSC-Medium.ttf") as Font
	var reg_base := load("res://assets/fonts/NotoSansSC-Regular.ttf") as Font

	_f_bold_100 = FontVariation.new()
	_f_bold_100.base_font = bold_base
	_f_bold_100.spacing_glyph = 5

	_f_med_100_36 = FontVariation.new()
	_f_med_100_36.base_font = med_base
	_f_med_100_36.spacing_glyph = 4

	_f_med_100_24 = FontVariation.new()
	_f_med_100_24.base_font = med_base
	_f_med_100_24.spacing_glyph = 2

	_f_reg_50 = FontVariation.new()
	_f_reg_50.base_font = reg_base
	_f_reg_50.spacing_glyph = 1


func _apply_psd_fonts(root3840: Control) -> void:
	for node_path in ["TodoIconLabel", "ContactIconLabel", "MapIconLabel"]:
		var lbl := root3840.get_node(node_path) as Label
		lbl.add_theme_font_override("font", _f_reg_50)
		lbl.add_theme_font_size_override("font_size", 24)
		lbl.add_theme_color_override("font_color", COLOR_WHITE)

	var emoji_lbl := root3840.get_node("EmojiBar/EmojiLabel") as Label
	emoji_lbl.add_theme_font_override("font", _f_bold_100)
	emoji_lbl.add_theme_font_size_override("font_size", 48)
	emoji_lbl.add_theme_color_override("font_color", COLOR_TITLE)

	var todo_title := _todo_panel.get_node("TodoTitle") as Label
	todo_title.add_theme_font_override("font", _f_bold_100)
	todo_title.add_theme_font_size_override("font_size", 48)
	todo_title.add_theme_color_override("font_color", COLOR_TITLE)

	_mini_map_header.add_theme_font_override("font", _f_med_100_36)
	_mini_map_header.add_theme_font_size_override("font_size", 36)
	_mini_map_header.add_theme_color_override("font_color", COLOR_INK)

	var contact_title := _contact_panel.get_node("ContactTitle") as Label
	contact_title.add_theme_font_override("font", _f_bold_100)
	contact_title.add_theme_font_size_override("font_size", 48)
	contact_title.add_theme_color_override("font_color", COLOR_TITLE)

	_unread_label.add_theme_font_override("font", _f_med_100_24)
	_unread_label.add_theme_font_size_override("font_size", 24)
	_unread_label.add_theme_color_override("font_color", COLOR_TITLE)

	_contact_detail_title.add_theme_font_override("font", _f_med_100_36)
	_contact_detail_title.add_theme_font_size_override("font_size", 36)
	_contact_detail_title.add_theme_color_override("font_color", COLOR_INK)

	_contact_detail_body.add_theme_font_override("font", _f_reg_50)
	_contact_detail_body.add_theme_font_size_override("font_size", 24)
	_contact_detail_body.add_theme_color_override("font_color", COLOR_INK)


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
	btn.add_theme_color_override("font_color", COLOR_TITLE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	var f_back := FontVariation.new()
	f_back.base_font = load("res://assets/fonts/NotoSansSC-Bold.ttf") as Font
	btn.add_theme_font_override("font", f_back)
	btn.add_theme_font_size_override("font_size", 14)


func _build_todos() -> void:
	var station_name := str(state.station) if state != null else "邮电新村"
	var trips := int(state.successful_trips) if state != null else 0
	var car_power := float(state.car_power) if state != null else 100.0
	var car_cap := 500
	var need_power := maxi(0, 200 - int(round(car_power)))

	_todo_items = [
		{
			"title": "核对站点停靠 · %s" % station_name,
			"sub": "已接入第 %d 日线路信息与周边站行情" % (int(state.day) if state != null else 1),
			"done": true,
		},
		{
			"title": "前往周边站点探索",
			"sub": "打开线路图前往四平路、江浦路等站（已出站 %d 次）" % trips,
			"done": trips > 0,
		},
		{
			"title": "储备车厢电力与整备",
			"sub": "电力%s（当前 %d/%d 度）" % [("已达标" if need_power == 0 else "还需%d/%d度" % [int(car_power), 200]), int(car_power), car_cap],
			"done": car_power >= 200.0,
		},
	]
	if _todo_panel.visible: Quests.mark_seen(state)
	_todo_dot.visible = Quests.has_unseen(state)
	if state.has_story("independent"):
		_todo_items = Quests.get_visible_quests(state)
	_render_todos()


func _render_todos() -> void:
	for child in _todo_rows_box.get_children():
		_todo_rows_box.remove_child(child)
		child.queue_free()

	if state.has_story("independent"):
		_render_quests()
		return
	var tex_checked := load("res://assets/textures/ui_pasocol/checkbox_checked.png") as Texture2D
	var tex_unchecked := load("res://assets/textures/ui_pasocol/checkbox_unchecked.png") as Texture2D

	for i in range(_todo_items.size()):
		var item: Dictionary = _todo_items[i]
		var y := 120.0 + float(i) * 100.0

		var title_lbl := Label.new()
		title_lbl.position = Vector2(32, y)
		title_lbl.size = Vector2(640, 42)
		title_lbl.text = str(item.title)
		title_lbl.add_theme_font_override("font", _f_med_100_36)
		title_lbl.add_theme_font_size_override("font_size", 36)
		title_lbl.add_theme_color_override("font_color", COLOR_INK)
		_todo_rows_box.add_child(title_lbl)

		var sub_lbl := Label.new()
		sub_lbl.position = Vector2(34, y + 48.0)
		sub_lbl.size = Vector2(656, 36)
		sub_lbl.text = str(item.sub)
		sub_lbl.add_theme_font_override("font", _f_reg_50)
		sub_lbl.add_theme_font_size_override("font_size", 24)
		sub_lbl.add_theme_color_override("font_color", COLOR_INK)
		_todo_rows_box.add_child(sub_lbl)

		var cb_btn := TextureButton.new()
		cb_btn.name = "TodoCheck_%d" % i
		cb_btn.position = Vector2(698, y + 2.0)
		cb_btn.size = Vector2(36, 36)
		cb_btn.texture_normal = tex_checked if bool(item.done) else tex_unchecked
		cb_btn.ignore_texture_size = true
		cb_btn.stretch_mode = TextureButton.STRETCH_SCALE
		cb_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cb_btn.disabled = state.has_story("independent")
		cb_btn.pressed.connect(_on_toggle_todo_item.bind(i))
		_todo_rows_box.add_child(cb_btn)


func _quest_label(parent: Control, value: String, px: int, color: Color, weight: String) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Helper.set_label(label,weight,px,0,color)
	parent.add_child(label)
	return label

func _render_quests() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "QuestScroll"
	scroll.position = Vector2(25, 116)
	scroll.size = _todo_rows_box.size - Vector2(50, 152)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	_todo_rows_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "QuestList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 16)
	scroll.add_child(list)
	# Keep all open objectives above the completed section, grouped within each.
	for finished in [false, true]:
		var group_name := ""
		for row in _todo_items:
			if row.done != finished: continue
			if group_name != row.group:
				group_name = row.group
				var heading := ("已完成 · " if finished else "") + group_name
				_quest_label(list, heading, 32, Color("8a4f4c"), "Bold")
			var card := PanelContainer.new()
			card.name = str(row.id)
			var style := StyleBoxFlat.new()
			style.bg_color = Color("f4f2f5") if finished else Color("fff8ec")
			style.border_color = Color("d5d0d6") if finished else Color("f2b84c")
			style.border_width_left = 7
			style.set_content_margin_all(16)
			card.add_theme_stylebox_override("panel",style)
			list.add_child(card)
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 16)
			card.add_child(line)
			var text := VBoxContainer.new()
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(text)
			var prefix := str(row.tag)+"  " if row.tag in ["1.1","1.2"] else ""
			_quest_label(text,prefix+str(row.title),34,COLOR_INK,"Medium")
			var sub := "已完成" if finished else str(row.progress_text)
			_quest_label(text,sub,27,Color("645a70"),"Regular")
			var check := TextureRect.new()
			check.name = "Status"
			check.texture = load("res://assets/textures/ui_pasocol/checkbox_%s.png" % ("checked" if finished else "unchecked"))
			check.custom_minimum_size = Vector2(44,44)
			check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			check.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(check)
			if finished: card.modulate.a = .70

func _on_toggle_todo_item(index: int) -> void:
	if state.has_story("independent"): return
	if index < 0 or index >= _todo_items.size():
		return
	_todo_items[index].done = not bool(_todo_items[index].done)
	SoundEvents.play("pc_checkbox")
	_render_todos()


func _build_contacts() -> void:
	_contacts = [
		{
			"name": "不知名的着急母亲",
			"snippet": "太麻烦你了！",
			"detail": "如果路过江浦路医院附近，请帮我留意一下纱布和换药包，站内急需医疗耗材。",
			"unread": false,
			"row_tex": "res://assets/textures/ui_pasocol/contact_row_0.png",
		},
		{
			"name": "神秘小孩",
			"snippet": "*表情*",
			"detail": "（发来了一张涂鸦：画着一辆亮着灯的地铁车厢停在四平路站台旁。）",
			"unread": true,
			"row_tex": "res://assets/textures/ui_pasocol/contact_row_1.png",
		},
		{
			"name": "复旦站值守员",
			"snippet": "通讯模块有余货",
			"detail": "18号线复旦大学站目前留有车载通讯模块，也收购各类电子零件与旧书资料。",
			"unread": false,
			"row_tex": "res://assets/textures/ui_pasocol/contact_row_2.png",
		},
	]
	if state.has_story("online"):
		var a_logs: Array = _story_ref.get_chat_log("xiao_a") if is_instance_valid(_story_ref) else []
		var a_snippet := "发条消息试试？"
		if not a_logs.is_empty():
			var last_a: Dictionary = a_logs[-1]
			a_snippet = str(last_a.get("text", "有事留言")).left(18)
		var a_unread: bool = not state.has_story("chat_opened/xiao_a")
		_contacts = [{
			"id": "xiao_a",
			"name": "小A",
			"snippet": a_snippet,
			"detail": "点击打开与小A的对话。",
			"unread": a_unread,
			"row_tex": "res://assets/textures/ui_pasocol/contact_row_1.png",
		}]
		if state.has_story("contact/xinru") or state.has_story("appointment"):
			var x_logs: Array = _story_ref.get_chat_log("xinru") if is_instance_valid(_story_ref) else []
			var x_snippet := "小A 推荐的联系人"
			if not x_logs.is_empty():
				var last_x: Dictionary = x_logs[-1]
				x_snippet = str(last_x.get("text", "抚顺路站见")).left(18)
			elif state.has_story("appointment"):
				x_snippet = "抚顺路站见"
			var x_unread: bool = not state.has_story("chat_opened/xinru")
			_contacts.append({
				"id": "xinru",
				"name": "心如止水",
				"snippet": x_snippet,
				"detail": "请到抚顺路站，和我及医生见一面。",
				"unread": x_unread,
				"row_tex": "res://assets/textures/ui_pasocol/contact_row_0.png",
			})
		_selected_contact = -1
	_render_contacts()
	_update_contact_icon_dot()


func _render_contacts() -> void:
	var rows_container := _contact_panel.get_node("ContactRows")
	for child in rows_container.get_children():
		rows_container.remove_child(child)
		child.queue_free()

	var unread_cnt := 0
	for c in _contacts:
		if bool(c.unread):
			unread_cnt += 1

	_unread_label.text = "有 %d 条消息未读" % unread_cnt
	_unread_dot.visible = unread_cnt > 0
	var text_w := _f_med_100_24.get_string_size(_unread_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_unread_dot.position = Vector2(28.0 + text_w + 10.0, 140.0)

	var dot_tex := load("res://assets/textures/ui_pasocol/unread_dot.png") as Texture2D

	for i in range(_contacts.size()):
		var c: Dictionary = _contacts[i]
		var row := Control.new()
		row.name = "ContactRow_%d" % i
		row.position = Vector2(0, 179.0 + float(i) * 181.0)
		row.size = Vector2(769, 181)

		var bg := TextureRect.new()
		bg.position = Vector2.ZERO
		bg.size = Vector2(769, 181)
		bg.texture = load(str(c.row_tex)) as Texture2D
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bg)

		var name_lbl := Label.new()
		name_lbl.position = Vector2(180, 37)
		name_lbl.size = Vector2(540, 42)
		name_lbl.text = str(c.name)
		name_lbl.add_theme_font_override("font", _f_med_100_36)
		name_lbl.add_theme_font_size_override("font_size", 36)
		name_lbl.add_theme_color_override("font_color", COLOR_INK)
		row.add_child(name_lbl)

		var sub_lbl := Label.new()
		sub_lbl.position = Vector2(180, 119)
		sub_lbl.size = Vector2(540, 36)
		sub_lbl.text = str(c.snippet)
		sub_lbl.add_theme_font_override("font", _f_reg_50)
		sub_lbl.add_theme_font_size_override("font_size", 24)
		sub_lbl.add_theme_color_override("font_color", COLOR_INK)
		row.add_child(sub_lbl)

		if bool(c.unread):
			var dot := TextureRect.new()
			dot.position = Vector2(136, 100)
			dot.size = Vector2(9, 9)
			dot.texture = dot_tex
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(dot)

		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.position = Vector2.ZERO
		hit.size = Vector2(769, 181)
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var hv := StyleBoxFlat.new()
		hv.bg_color = Color(1, 1, 1, 0.14)
		hit.add_theme_stylebox_override("hover", hv)
		hit.add_theme_stylebox_override("pressed", hv)
		hit.pressed.connect(_on_select_contact.bind(i))
		row.add_child(hit)

		rows_container.add_child(row)

	if _selected_contact >= 0 and _selected_contact < _contacts.size():
		var sel: Dictionary = _contacts[_selected_contact]
		_contact_detail_title.text = str(sel.name)
		_contact_detail_body.text = str(sel.detail)
	elif state != null and state.has_story("online"):
		var bal: int = _story_ref.get_comm_balance() if is_instance_valid(_story_ref) else int(state.story.get("balance", 0))
		_contact_detail_title.text = "通讯账户"
		_contact_detail_body.text = "本地消息已开通 · 当前余额 %d kWh\n\n点击上方联系人进入聊天窗口。" % bal
	else:
		_contact_detail_title.text = ""
		_contact_detail_body.text = "点击上方联系人查看终端消息。"


func _on_select_contact(index: int) -> void:
	if index < 0 or index >= _contacts.size():
		return
	var sel: Dictionary = _contacts[index]
	SoundEvents.play("pc_message_select")
	if state != null and state.has_story("online") and sel.has("id"):
		chat_contact_opened.emit(str(sel.id))
		return
	_selected_contact = index
	_contacts[index].unread = false
	_render_contacts()
	_update_contact_icon_dot()


func _build_mini_map() -> void:
	var station_name := str(state.station) if state != null else "邮电新村"
	_mini_map_header.text = "当前位于：%s" % station_name

	for child in _mini_map_world.get_children():
		_mini_map_world.remove_child(child)
		child.queue_free()

	var cache := get_node_or_null("/root/UiAssetCache")
	var raw: Dictionary = cache.get_json(MAP_LAYOUT_PATH) if cache != null else JSON.parse_string(FileAccess.get_file_as_string(MAP_LAYOUT_PATH))
	var mm: Dictionary = cache.get_json(MINIMAP_META_PATH) if cache != null else JSON.parse_string(FileAccess.get_file_as_string(MINIMAP_META_PATH))
	var stations: Dictionary = raw.get("stations", {})

	if not mm.is_empty():
		# Fast path: single 1300x1000 lightweight base + names + only active line overlay!
		var roi: Array = mm.get("roi_psd", [100, 400, 2700, 2400])
		var mm_scale := float(mm.get("scale", 0.5))
		var inv_scale := 1.0 / mm_scale
		var origin := Vector2(float(roi[0]), float(roi[1]))

		var base_sp := Sprite2D.new()
		base_sp.centered = false
		base_sp.position = origin
		base_sp.scale = Vector2.ONE * inv_scale
		base_sp.texture = cache.get_tex(str(mm.base_texture)) if cache != null else load(str(mm.base_texture))
		_mini_map_world.add_child(base_sp)

		var active_lines := Rail.station_lines(station_name)
		var hi_map: Dictionary = mm.get("highlight_lines", {})
		for lnum in active_lines:
			if not Rail.line_connected(int(lnum)):
				continue
			var key := str(int(lnum))
			if hi_map.has(key):
				var l_sp := Sprite2D.new()
				l_sp.centered = false
				l_sp.position = origin
				l_sp.scale = Vector2.ONE * inv_scale
				l_sp.texture = cache.get_tex(str(hi_map[key])) if cache != null else load(str(hi_map[key]))
				_mini_map_world.add_child(l_sp)

		var names_sp := Sprite2D.new()
		names_sp.centered = false
		names_sp.position = origin
		names_sp.scale = Vector2.ONE * inv_scale
		names_sp.texture = cache.get_tex(str(mm.names_texture)) if cache != null else load(str(mm.names_texture))
		_mini_map_world.add_child(names_sp)
	else:
		var layers: Dictionary = raw.get("layers", {})
		_spawn_map_tiles(_mini_map_world, layers.get("line_grey", []))
		_spawn_map_tiles(_mini_map_world, layers.get("station_symbols", []))
		_spawn_map_tiles(_mini_map_world, layers.get("station_names", []))

	# 4. Position current station centered in the visible mini-map body (below header 89px)
	if stations.has(station_name):
		var meta: Dictionary = stations[station_name]
		var center_psd := Vector2(float(meta.center[0]), float(meta.center[1]))
		var marker := Node2D.new()
		marker.draw.connect(func():
			marker.draw_arc(center_psd, 44.0, 0.0, TAU, 40, Color(0.96, 0.72, 0.25, 0.95), 5.0, true)
		)
		_mini_map_world.add_child(marker)
		_mini_map_world.scale = Vector2.ONE * MINI_MAP_SCALE
		var body_center := Vector2(761.0 * 0.5, 89.0 + (627.0 - 89.0) * 0.5)
		_mini_map_world.position = body_center - center_psd * MINI_MAP_SCALE


func _spawn_map_tiles(parent: Node2D, tile_list: Array) -> void:
	for tile in tile_list:
		var tex := load(str(tile.texture)) as Texture2D
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.position = Vector2(float(tile.rect[0]), float(tile.rect[1]))
		parent.add_child(sp)
