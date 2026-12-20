extends CanvasLayer

const SoundEvents = preload("res://scripts/core/sound_events.gd")

signal advance
signal selected(index: int)
signal named(value: String)

const Caption = preload("res://scenes/ui/exploration_subtitle.tscn")
const Portrait = preload("res://scenes/ui/cabin_dialogue.tscn")
const Ink = Color("302b44")
const Gold = Color("ffdc93")
const PLAYER_TEXT := Color("ffdf54")
var panel: Control
var words: Label
var speaker: Label
var prompt: Label
var frame: Panel
var controls: HBoxContainer
var line_edit: LineEdit
var shield: ColorRect
var root: Control
var style := ""
var speed := 28.0
var elapsed := 0.0
var auto_delay := 0.0
var finished := false
var blocking := false

func _ready() -> void:
	layer = 28
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = get_parent().theme
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield = ColorRect.new()
	shield.color = Color.TRANSPARENT
	shield.gui_input.connect(_clicked)
	root.add_child(shield)
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame = Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := StyleBoxFlat.new()
	border.draw_center = false
	border.border_color = Gold
	border.set_border_width_all(3)
	border.set_corner_radius_all(7)
	frame.add_theme_stylebox_override("panel", border)
	root.add_child(frame)
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 19)
	prompt.add_theme_color_override("font_color", Gold)
	prompt.add_theme_stylebox_override("normal", _box(Ink))
	prompt.position = Vector2(340, 22)
	prompt.size = Vector2(600, 44)
	root.add_child(prompt)
	controls = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 14)
	controls.position = Vector2(40, 414)
	controls.size = Vector2(1200, 54)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(controls)
	reset()

func _box(tint: Color) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color = tint
	bg.set_corner_radius_all(6)
	bg.content_margin_left = 16
	bg.content_margin_right = 16
	return bg

func _button(title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(118,44)
	b.add_theme_font_size_override("font_size",19)
	b.add_theme_stylebox_override("normal",_box(Ink))
	b.add_theme_stylebox_override("hover",_box(Color("594364")))
	b.add_theme_color_override("font_color",Gold)
	b.pressed.connect(callback)
	return b

func reset() -> void:
	for item in controls.get_children():
		controls.remove_child(item)
		item.queue_free()
	line_edit = null
	for item in [shield,frame,prompt,controls]: item.hide()
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel = null
	blocking = false
	finished = false

func show_line(data: Dictionary, who: String, text: String, is_player: bool) -> void:
	reset()
	style = data.get("style","radio")
	blocking = style != "radio" or data.get("pause",false) or data.has("choices") or data.has("input")
	shield.visible = blocking
	panel = Portrait.instantiate() if style == "portrait" else Caption.instantiate()
	root.add_child(panel)
	root.move_child(panel, 1)
	var box: Control = panel.get_node("TextBox" if style=="portrait" else "Caption")
	words = box.get_node("Words")
	if is_player and style in ["radio", "message"]:
		words.add_theme_color_override("font_color", PLAYER_TEXT)
	speaker = box.get_node("Speaker/Name" if style=="portrait" else "NamePlate/Speaker")
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.gui_input.connect(_clicked)
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if style == "portrait":
		var portrait: TextureRect = panel.get_node("Portrait")
		portrait.modulate = Color.WHITE if is_player else Color(0.7,0.7,0.77)
		if data.has("portrait_x"): portrait.position.x = data.portrait_x
		if data.has("portrait_y"): portrait.position.y = data.portrait_y
		if data.has("scale"): portrait.scale = Vector2.ONE * float(data.scale)
		if data.has("flip"): portrait.flip_h = data.flip
		if data.has("texture") and str(data.texture).begins_with("res://assets/") and ResourceLoader.exists(data.texture):
			portrait.texture = load(data.texture)
	elif style == "message":
		shield.color = Color(0.06,0.05,0.12,0.4)
		box.position = Vector2(275,270)
	if style != "message": shield.color = Color.TRANSPARENT
	if data.has("font_size"): words.add_theme_font_size_override("font_size", int(data.font_size))
	speaker.text = who
	words.text = text
	speed = float(data.get("speed",28))
	auto_delay = float(data.get("auto",0))
	elapsed = 0.0
	words.visible_characters = 0 if speed > 0 else -1
	box.get_node("Continue").visible = false

func _clicked(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		get_viewport().set_input_as_handled()
		proceed()

func proceed() -> void:
	if not is_instance_valid(panel) or controls.visible: return
	SoundEvents.play("dialogue_advance")
	if not finished:
		_finish_text()
	else:
		advance.emit()

func _finish_text() -> void:
	finished = true
	elapsed = 0.0
	words.visible_characters = -1
	words.get_parent().get_node("Continue").show()

func _process(delta: float) -> void:
	if not visible or not is_instance_valid(panel) or controls.visible: return
	elapsed += delta
	if not finished:
		var before := words.visible_characters
		words.visible_characters = int(elapsed * speed) if speed > 0 else -1
		if floori(words.visible_characters / 3.0) > floori(before / 3.0): SoundEvents.play("dialogue_blip")
		if speed <= 0 or words.visible_characters >= words.get_total_character_count(): _finish_text()
	elif auto_delay > 0 and elapsed >= auto_delay:
		advance.emit()

func options(items: Array, default_name: String) -> void:
	if not selected.is_connected(_choice_sound): selected.connect(_choice_sound)
	_finish_text()
	words.get_parent().get_node("Continue").hide()
	controls.position.y = 410 if style == "portrait" else 456
	controls.show()
	if not default_name.is_empty():
		line_edit = LineEdit.new()
		line_edit.custom_minimum_size = Vector2(320, 44)
		line_edit.max_length = 8
		line_edit.text = default_name
		line_edit.add_theme_font_size_override("font_size",22)
		line_edit.add_theme_color_override("font_color", Gold)
		line_edit.add_theme_color_override("caret_color", Gold)
		line_edit.add_theme_color_override("selection_color", Color("6f5a87"))
		var le_box := _box(Ink)
		le_box.border_color = Gold
		le_box.set_border_width_all(2)
		var le_focus := le_box.duplicate() as StyleBoxFlat
		le_focus.bg_color = Color("3c3452")
		line_edit.add_theme_stylebox_override("normal", le_box)
		line_edit.add_theme_stylebox_override("focus", le_focus)
		controls.add_child(line_edit)
		line_edit.grab_focus()
		line_edit.select_all()
		line_edit.text_submitted.connect(_submit)
		controls.add_child(_button("确认名字",func(): _submit(line_edit.text)))
	for i in items.size():
		controls.add_child(_button(items[i].label,selected.emit.bind(i)))

func _submit(value: String) -> void:
	if value.strip_edges().is_empty():
		guide("请先填写名字")
		return
	named.emit(value.strip_edges())
	SoundEvents.play("dialogue_choice")

func guide(text: String) -> void:
	prompt.visible = not text.is_empty()
	prompt.text = text

func highlight(rect: Rect2) -> void:
	frame.visible = rect.has_area()
	if frame.visible:
		frame.position = rect.position - Vector2(4,4)
		frame.size = rect.size + Vector2(8,8)
		frame.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 200.0)

func _choice_sound(_index: int) -> void:
	SoundEvents.play("dialogue_choice")
