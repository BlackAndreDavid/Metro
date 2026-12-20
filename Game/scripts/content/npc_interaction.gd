extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent PSD-styled exploration dialogue host matching vehicle_overlay / ui_load / ui_charging.

const Dialogue = preload("res://scripts/commerce/customer_dialogue.gd")
const Motion = preload("res://scripts/ui/ui_motion.gd")
const PANEL_TEX := "res://assets/textures/ui_load/panel_bg.png"
const TITLE_BADGE_TEX := "res://assets/textures/ui_charging/title_badge.png"
const CLOSE_BTN_TEX := "res://assets/textures/ui_charging/close_btn.png"
const CANCEL_BTN_TEX := "res://assets/textures/ui_hud/confirm_btn.png"

const COLOR_INK := Color("342b44")
const COLOR_DIM := Color("6a6275")
const COLOR_LIGHT := Color("cccccc")

const PANEL_RECT := Rect2(1010, 390, 1820, 1380)
const TITLE_RECT := Rect2(978, 360, 560, 128)
const CLOSE_RECT := Rect2(2700, 396, 118, 70)

var state: RefCounted
var street: Control
var encounter: Dictionary
var story: Dictionary
var title: Label
var text: RichTextLabel
var choices: VBoxContainer


func setup(owner_state: RefCounted, surface: Control, npc_id: String) -> void:
	state = owner_state
	street = surface
	encounter = Dialogue.encounter(state, npc_id)
	var r := build_viewport(true)

	var backdrop := ColorRect.new()
	backdrop.name = "DarkMask"
	backdrop.size = Vector2(3840, 2160)
	backdrop.color = Color(0.05, 0.04, 0.08, 0.58)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(backdrop)

	var modal := Control.new()
	modal.name = "Modal"
	modal.size = Vector2(3840, 2160)
	modal.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_child(modal)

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
	modal.add_child(panel_bg)

	add_tex(modal, "TitleBadge", TITLE_BADGE_TEX, TITLE_RECT)
	title = add_lbl(modal, "Title", "", TITLE_RECT, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	var cbg := add_tex(modal, "CloseBg", CLOSE_BTN_TEX, CLOSE_RECT)
	var close_icon := Helper.make_invisible_btn(modal, "Close", CLOSE_RECT, finish_interaction, [cbg])

	var text_frame := Panel.new()
	text_frame.position = Vector2(1110, 540)
	text_frame.size = Vector2(1620, 480)
	text_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tf_sb := StyleBoxFlat.new()
	tf_sb.bg_color = Color("f1eff5")
	tf_sb.border_color = Color("d1ccd9")
	tf_sb.set_border_width_all(3)
	tf_sb.set_corner_radius_all(16)
	text_frame.add_theme_stylebox_override("panel", tf_sb)
	modal.add_child(text_frame)

	text = RichTextLabel.new()
	text.name = "Body"
	text.position = Vector2(1158, 580)
	text.size = Vector2(1524, 400)
	text.bbcode_enabled = true
	text.add_theme_font_override("normal_font", Helper.make_font("Medium", 46.0, 40))
	text.add_theme_font_size_override("normal_font_size", 46)
	text.add_theme_color_override("default_color", COLOR_INK)
	text.add_theme_constant_override("line_separation", 18)
	modal.add_child(text)

	var scroll := ScrollContainer.new()
	scroll.name = "ChoicesScroll"
	scroll.position = Vector2(1110, 1068)
	scroll.size = Vector2(1620, 446)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal.add_child(scroll)

	choices = VBoxContainer.new()
	choices.name = "Choices"
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 22)
	scroll.add_child(choices)

	var leave_rect := Rect2(1610, 1560, 620, 120)
	var lv_bg := add_tex(modal, "LeaveBg", CANCEL_BTN_TEX, leave_rect)
	var lv_lbl := add_lbl(modal, "LeaveLbl", "离开对话", leave_rect, "Medium", 42.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(modal, "Leave", leave_rect, finish_interaction, [lv_bg, lv_lbl])

	modal.move_child(close_icon, -1)
	street.interacting_npc = true
	Motion.pop_in(modal, 26.0, 0.96, 0.20)
	next_story()


func _make_choice_btn(label_text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(1580, 114)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_override("font", Helper.make_font("Medium", 40.0, 30))
	btn.add_theme_font_size_override("font_size", 40)
	btn.add_theme_color_override("font_color", Color("efefef"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("3a324d")
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 40
	normal.content_margin_right = 40
	normal.content_margin_top = 18
	normal.content_margin_bottom = 18
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("52466a")
	hover.border_color = Color("ffdc93")
	hover.set_border_width_all(3)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("2d263d")
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.pressed.connect(callback)
	return btn


func finish_interaction() -> void:
	if is_instance_valid(street):
		street.interacting_npc = false
	queue_free()


func next_story() -> void:
	story = Dialogue.pending(state, encounter)
	if story.is_empty():
		title.text = Dialogue.customer_by_id(Dialogue.Customers.definition(int(encounter.visitor)).id).name
		text.text = "对方暂时没有新的消息。"
		for child in choices.get_children():
			child.queue_free()
		return
	show_node(state.dialogue_progress.get(encounter.id, {}).get("node", story.start))


func show_node(id: String) -> void:
	var node := Dialogue.enter(state, encounter, story, id)
	var npc: Dictionary = Dialogue.Customers.definition(int(encounter.visitor))
	title.text = node.get("speaker", npc.name)
	text.text = node.text
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	var index := 0
	for choice in Dialogue.Meeting.new(story).replies(id):
		if Dialogue.matches(state, choice.get("conditions", {}), npc.id):
			choices.add_child(_make_choice_btn(choice.text, select_choice.bind(choice, id, index)))
		index += 1
	if choices.get_child_count() == 0:
		var lbl: String = "继续" if node.get("next", "") != "" else "结束对话"
		choices.add_child(_make_choice_btn(lbl, advance.bind(node.get("next", ""))))


func select_choice(choice: Dictionary, node: String, index: int) -> void:
	Dialogue.apply_effects(state, encounter, story, node + "/choice/" + str(index), choice.get("effects", {}))
	advance(choice.get("next", ""))


func advance(next: String) -> void:
	if next != "":
		show_node(next)
	else:
		Dialogue.finish(state, encounter, story)
		next_story()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		finish_interaction()
