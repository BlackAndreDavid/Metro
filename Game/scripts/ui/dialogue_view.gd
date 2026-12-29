extends CanvasLayer

const SoundEvents = preload("res://scripts/core/sound_events.gd")

signal advance
signal skip
signal selected(index: int)
signal named(value: String)

const Caption = preload("res://scenes/ui/exploration_subtitle.tscn")
const Portrait = preload("res://scenes/ui/cabin_dialogue.tscn")
const PORTRAIT_LAYOUT = preload("res://content/dialogue_layout.json")
const PortraitLoader = preload("res://scripts/content/project_texture.gd")
const Ink = Color("302b44")
const Gold = Color("ffdc93")
const PLAYER_TEXT := Color("ffdf54")
var panel: Control
var words: Label
var speaker: Label
var prompt: Label
var frame: Panel
var cabin_frame: Panel
var controls: HBoxContainer
var line_edit: LineEdit
var shield: ColorRect
var service: Button
var ending: ColorRect
var root: Control
var style := ""
var speed := 28.0
var elapsed := 0.0
var auto_delay := 0.0
var finished := false
var blocking := false
var speaking_portrait: TextureRect
var speaking_frame := Rect2()
var speaking_alignment := 0.0
var portrait_reference_sizes := {}
var portrait_textures := {}
var portrait_frames: Array[Texture2D] = []
var portrait_fps := 0.0
var portrait_clock := 0.0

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
	controls.z_index = 23
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 14)
	controls.position = Vector2(40, 414)
	controls.size = Vector2(1200, 54)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(controls)
	service = _button("", _service_sound)
	service.name = "StationAction"
	root.add_child(service)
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

func _service_sound() -> void:
	SoundEvents.play("dialogue_choice")

func offer(title: String) -> void:
	service.visible = not title.is_empty()
	if service.visible and service.text != title:
		service.text = title
		service.size = Vector2(264, 46)
		service.position = Vector2(508, 581)

func reset() -> void:
	service.hide()
	if ending != null:
		ending.hide()
		ending.queue_free()
		ending = null
	if is_instance_valid(cabin_frame): cabin_frame.hide()
	for item in controls.get_children():
		controls.remove_child(item)
		item.queue_free()
	line_edit = null
	for item in [shield,frame,prompt,controls]: item.hide()
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel = null
	portrait_frames.clear()
	speaking_portrait = null
	portrait_clock = 0.0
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
	speaker.get_parent().visible = who.strip_edges() not in ["", "旁白"]
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.gui_input.connect(_clicked)
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if style == "portrait":
		_layout_portrait(box, data, who, is_player)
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

func _layout_portrait(box: TextureRect, data: Dictionary, who: String, is_player: bool) -> void:
	var player: TextureRect = panel.get_node("Portrait")
	var npc: TextureRect = panel.get_node("NpcPortrait")
	var narrator := who.strip_edges() in ["", "旁白"]
	var show_art := not narrator and bool(data.get("show_portrait", true))
	player.texture = portrait_image(data.get("player_texture", ""))
	npc.texture = portrait_image(data.get("npc_texture", ""))
	if is_player:
		speaking_portrait = player
	elif data.get("npc_speaking", true):
		speaking_portrait = npc
	if show_art and speaking_portrait:
		speaking_portrait.texture = portrait_image(data.get("texture", ""))
		var animation: Dictionary = data.get("character_animation", {})
		for path: String in animation.get("frames", []):
			var frame_texture := portrait_image(path)
			if frame_texture != null:
				portrait_frames.append(frame_texture)
		portrait_fps = maxf(0.0, float(animation.get("fps", 0)))
		if not portrait_frames.is_empty():
			speaking_portrait.texture = portrait_frames[0]
	player.visible = show_art and player.texture != null
	npc.visible = show_art and npc.texture != null
	var defaults: Dictionary = PORTRAIT_LAYOUT.data
	var mode := "with_portrait" if player.visible or npc.visible else "without_portrait"
	var layout: Dictionary = defaults[mode].duplicate()
	layout.merge(data.get("presentation", {}).get(mode, {}), true)
	box.position = Vector2(layout.x, layout.y)
	box.size = Vector2(defaults.width, defaults.height)
	box.self_modulate.a = float(layout.opacity)
	words.offset_left = layout.text_x
	words.offset_top = layout.text_y
	var nameplate: Control = box.get_node("Speaker")
	nameplate.position.x = words.position.x
	nameplate.visible = not narrator
	box.get_node("Skip").pressed.connect(skip.emit)
	if player.visible:
		_place_portrait(player, layout, data, true)
	if npc.visible:
		_place_portrait(npc, layout, data, false)

func _place_portrait(art: TextureRect, layout: Dictionary, data: Dictionary, right: bool) -> void:
	var defaults: Dictionary = PORTRAIT_LAYOUT.data
	var active := art == speaking_portrait
	var overrides: Dictionary = data if active else {}
	art.modulate = Color.WHITE if active else Color(0.7, 0.7, 0.77)
	art.flip_h = overrides.get("flip", false)
	var factor := float(layout.portrait_scale if right else layout.npc_scale) * float(overrides.get("scale", 1.0))
	var frame_size := Vector2(defaults.portrait_width, defaults.portrait_height) * factor
	var left := float(layout.portrait_x + defaults.portrait_width) - frame_size.x if right else float(layout.npc_x)
	var top := float(layout.portrait_y if right else layout.npc_y)
	var bounds := Rect2(Vector2(overrides.get("portrait_x", left), overrides.get("portrait_y", top)), frame_size)
	var alignment := 0.5 if overrides.has("portrait_x") else (1.0 if right else 0.0)
	if active:
		speaking_frame = bounds
		speaking_alignment = alignment
	_align_portrait(art, bounds, alignment)

func portrait_image(path: String) -> Texture2D:
	if not path.begins_with("res://assets/"):
		return null
	if not portrait_textures.has(path):
		var texture := PortraitLoader.load_texture(path)
		var region: Array = PORTRAIT_LAYOUT.data.portrait_regions.get(path, [])
		if texture and not region.is_empty():
			portrait_reference_sizes[texture] = Vector2(region[0], region[1])
		portrait_textures[path] = texture
	return portrait_textures[path]

func _align_portrait(art: TextureRect, bounds: Rect2, alignment: float) -> void:
	# Fit the reference area, then draw the whole PNG behind the dialogue box.
	var source := art.texture.get_size()
	var reference: Vector2 = portrait_reference_sizes.get(art.texture, source)
	var fit := minf(bounds.size.x / reference.x, bounds.size.y / reference.y)
	var reference_width := reference.x * fit
	art.size = source * fit
	art.position = bounds.position
	art.position.x += (bounds.size.x - reference_width) * alignment
	if art.flip_h:
		art.position.x -= art.size.x - reference_width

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
	if not visible or not is_instance_valid(panel): return
	if portrait_frames.size() > 1:
		var portrait := speaking_portrait
		if portrait.visible:
			portrait_clock += delta
			var current := portrait_frames[int(portrait_clock * portrait_fps) % portrait_frames.size()]
			if portrait.texture != current:
				portrait.texture = current
				_align_portrait(portrait, speaking_frame, speaking_alignment)
	if controls.visible: return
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
	if style == "portrait":
		var box: Control = panel.get_node("TextBox")
		box.get_node("Skip").hide()
		controls.position.y = maxf(0.0, box.position.y - 110.0)
	else:
		controls.position.y = 456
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

func highlight(rect: Rect2, actors: Node2D = null) -> void:
	# Cabin targets live in a 3840px subviewport. Draw under the actors in the same canvas.
	if is_instance_valid(cabin_frame): cabin_frame.hide()
	frame.visible = rect.has_area() and actors == null
	if actors and rect.has_area():
		if not is_instance_valid(cabin_frame) or cabin_frame.get_parent() != actors:
			cabin_frame = frame.duplicate() as Panel
			cabin_frame.scale = Vector2.ONE * 3
			actors.add_child(cabin_frame)
			actors.move_child(cabin_frame, 0)
		cabin_frame.position = actors.get_global_transform_with_canvas().affine_inverse() * ((rect.position - Vector2(4,4)) * 3)
		cabin_frame.size = rect.size + Vector2(8,8)
		cabin_frame.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 200.0)
		cabin_frame.show()
	if frame.visible:
		frame.position = rect.position - Vector2(4,4)
		frame.size = rect.size + Vector2(8,8)
		frame.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 200.0)

func _choice_sound(_index: int) -> void:
	SoundEvents.play("dialogue_choice")

func _end_label(parent: Control, text: String, y: int, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	label.position = Vector2(0, y)
	label.size = Vector2(1280, font_size + 20)
	return label

func show_ending(copy: Dictionary, resume: Callable, menu: Callable) -> void:
	reset()
	blocking = true
	ending = ColorRect.new()
	ending.name = "DemoEnding"
	ending.color = Color(0.058, 0.054, 0.101, 0)
	root.add_child(ending)
	ending.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mail := _end_label(ending, copy.notification, 321, 27, Gold)
	mail.add_theme_stylebox_override("normal", _box(Ink))
	mail.position = Vector2(458, 222)
	mail.size = Vector2(364, 62)
	mail.hide()
	var card := Control.new()
	card.name = "Credits"
	ending.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.hide()
	card.modulate.a = 0
	_end_label(card, copy.title, 128, 50, Gold)
	_end_label(card, copy.thanks, 218, 29, Color.WHITE)
	var line := ColorRect.new()
	line.color = Color(Gold, 0.55)
	line.position = Vector2(593, 302)
	line.size = Vector2(94, 2)
	card.add_child(line)
	_end_label(card, copy.body, 340, 23, Color.WHITE)
	_end_label(card, copy.free_play, 391, 20, Color("cfccdb"))
	var buttons := HBoxContainer.new()
	buttons.position = Vector2(0, 513)
	buttons.size = Vector2(1280, 50)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	card.add_child(buttons)
	for item in [[copy.resume, resume], [copy.menu, menu]]:
		var button := _button(item[0], item[1])
		button.custom_minimum_size.x = 196
		buttons.add_child(button)
	buttons.get_child(0).add_theme_stylebox_override("normal", _box(Color("864338")))
	buttons.get_child(0).add_theme_color_override("font_color", Color.WHITE)
	var tween := ending.create_tween()
	tween.tween_interval(1.2)
	tween.tween_callback(func():
		SoundEvents.play("pc_message_select")
		mail.show())
	tween.tween_interval(1.9)
	tween.tween_property(ending, "color:a", 1.0, 1.05)
	tween.parallel().tween_property(mail, "modulate:a", 0.0, 0.7)
	tween.tween_callback(card.show)
	tween.tween_property(card, "modulate:a", 1.0, 0.6)
