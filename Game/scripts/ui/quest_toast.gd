extends CanvasLayer
## Single non-modal queue, owned by the current Home scene.
const Motion = preload("res://scripts/ui/ui_motion.gd")
const Helper = preload("res://scripts/ui/psd_ui_helper.gd")
const BRICK := Color("8a4f4c")
const INK := Color("342743")
const GOLD := Color("f2b84c")
const WIDTH := 1068.0
var pending: Array[Dictionary] = []
var current: Dictionary = {}
var _card: Panel
var _header: Label
var _title: Label
var _body: Label
var _tick: TextureRect
var _elapsed := 0.0
var _leaving := false
var _home: Control

func _ready() -> void:
	_home = get_parent()
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "QuestToast"
	_card = Panel.new()
	_card.name = "Notice"
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_card.size = Vector2(WIDTH, 324)
	_card.scale = Vector2.ONE / 3.0
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.gui_input.connect(_on_input)
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.shadow_color = Color("221b3290")
	style.shadow_size = 16
	style.shadow_offset = Vector2(0, 8)
	_card.add_theme_stylebox_override("panel", style)
	add_child(_card)
	_bar(BRICK, Rect2(0, 0, WIDTH, 80))
	_bar(GOLD, Rect2(0, 80, 13, 244))
	_header = _label("Header", Rect2(42, 0, 905, 80), 41, "Bold", Color("f5efee"))
	_label("Dismiss", Rect2(976, -2, 76, 80), 56, "Medium", Color.WHITE).text = "×"
	_tick = TextureRect.new()
	_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tick.position = Vector2(42, 119)
	_tick.size = Vector2(52, 52)
	_card.add_child(_tick)
	_title = _label("Title", Rect2(119, 98, WIDTH-142, 92), 54, "Medium", INK)
	_body = _label("Detail", Rect2(44, 188, WIDTH-72, 116), 41, "Regular", Color("60566b"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reset()

func _bar(color: Color, bounds: Rect2) -> void:
	var bar := ColorRect.new()
	bar.color = color
	bar.position = bounds.position
	bar.size = bounds.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(bar)

func _label(key: String, bounds: Rect2, px: int, weight: String, color: Color) -> Label:
	var label := Label.new()
	label.name = key
	label.position = bounds.position
	label.size = bounds.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Helper.set_label(label, weight, px, 0, color)
	_card.add_child(label)
	return label

func reset() -> void:
	pending.clear()
	current = {}
	_card.hide()
	_leaving = false
	set_process(false)

# A player can claim or install while a previous notification is waiting behind dialogue.
func _obsolete(notice: Dictionary) -> bool:
	if notice.task.id == "m_fushun_revisit":
		return not notice.completed and _home.state.has_story(notice.task.complete)
	return notice.task.has("step") and notice.task.step != _home.Quests.mail_step(_home.state)

func enqueue(batch: Array[Dictionary]) -> void:
	for i in range(pending.size() - 1, -1, -1):
		if _obsolete(pending[i]): pending.remove_at(i)
	if not current.is_empty() and _obsolete(current): _finish()
	if batch.is_empty(): return
	pending.append_array(batch)
	set_process(true)

func _process(delta: float) -> void:
	var blocked: bool = get_tree().paused or is_instance_valid(_home.settings_panel) or _home.story.ui.blocking or _home.screen == "game_over"
	# The notice covers the first contact and consumes clicks on the conversation.
	if _home.screen == "computer" and is_instance_valid(_home.view) and _home.view.is_contact_open():
		blocked = true
	if blocked:
		_card.hide()
		return
	if current.is_empty():
		if pending.is_empty():
			set_process(false)
			return
		current = pending.pop_front()
		_show_notice()
	_card.show()
	_card.position.y = _notice_y()
	_elapsed += delta
	if _leaving:
		_card.modulate.a = maxf(0, 1 - _elapsed / 0.18)
		if _elapsed >= 0.18: _finish()
	elif _elapsed >= (2.75 if current.completed else 4.5):
		dismiss()

func _notice_y() -> float:
	match _home.screen:
		"surface": return 230.0
		"cabin": return 200.0
		_: return 74.0

func _show_notice() -> void:
	_elapsed = 0
	_leaving = false
	var row: Dictionary = current.task
	var done: bool = current.completed
	var tag: String = "" if row.tag.is_empty() else "   " + row.tag
	_header.text = ("待办已完成" if done else row.toast_title) + "  ·  " + row.group + tag
	_title.text = row.title
	_body.text = row.toast_body
	if done: _body.text = "已在电脑待办清单中勾选。"
	elif row.done: _body.text = "此前已达成，已计入本次待办。"
	_tick.texture = load("res://assets/textures/ui_pasocol/checkbox_%s.png" % ("checked" if row.done else "unchecked"))
	_card.position = Vector2(1280.0-WIDTH/3.0-24.0, _notice_y())
	_card.set_meta("_motion_base_pos", _card.position)
	_card.modulate.a = 1.0
	_card.show()
	Motion.slide_in(_card, Vector2(110,0), .24)

func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_card.accept_event()
		dismiss()

func dismiss() -> void:
	if current.is_empty() or _leaving: return
	if Motion.is_headless():
		_finish()
		return
	if _card.has_meta("_motion_tw"):
		_card.get_meta("_motion_tw").kill()
	_leaving = true
	_elapsed = 0

func _finish() -> void:
	_card.hide()
	current = {}
	_leaving = false
