extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent PSD-styled exploration cabinet overlay matching vehicle_overlay / ui_load / ui_charging.

const SoundEvents = preload("res://scripts/core/sound_events.gd")
const Motion = preload("res://scripts/ui/ui_motion.gd")
const PANEL_TEX := "res://assets/textures/ui_load/panel_bg.png"
const TITLE_BADGE_TEX := "res://assets/textures/ui_charging/title_badge.png"
const CLOSE_BTN_TEX := "res://assets/textures/ui_charging/close_btn.png"
const ACTION_BTN_TEX := "res://assets/textures/ui_charging/action_btn.png"
const CANCEL_BTN_TEX := "res://assets/textures/ui_hud/confirm_btn.png"

const COLOR_INK := Color("342b44")
const COLOR_DIM := Color("6a6275")
const COLOR_LIGHT := Color("cccccc")

const PANEL_RECT := Rect2(1070, 390, 1700, 1380)
const TITLE_RECT := Rect2(1038, 360, 520, 128)
const CLOSE_RECT := Rect2(2640, 396, 118, 70)

var state: RefCounted
var street: Control
var controller: Control
var cabinet: String
var contents: VBoxContainer


func setup(owner_state: RefCounted, surface: Control, home: Control, id: String) -> void:
	state = owner_state
	street = surface
	controller = home
	cabinet = id
	var r := build_viewport(true)

	var dim := ColorRect.new()
	dim.name = "DarkMask"
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.05, 0.04, 0.08, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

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
	add_lbl(modal, "Title", "储物柜 · 物资", TITLE_RECT, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	var cbg := add_tex(modal, "CloseBg", CLOSE_BTN_TEX, CLOSE_RECT)
	var close_btn := Helper.make_invisible_btn(modal, "Close", CLOSE_RECT, finish, [cbg])

	var scroll := ScrollContainer.new()
	scroll.name = "ContentsScroll"
	scroll.position = Vector2(1170, 540)
	scroll.size = Vector2(1500, 950)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal.add_child(scroll)

	contents = VBoxContainer.new()
	contents.name = "Contents"
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", 22)
	scroll.add_child(contents)

	var take_all_rect := Rect2(1260, 1550, 620, 124)
	var ta_bg := add_tex(modal, "TakeAllBg", ACTION_BTN_TEX, take_all_rect)
	var ta_lbl := add_lbl(modal, "TakeAllLbl", "一键拾取全部", take_all_rect, "Medium", 44.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(modal, "TakeAll", take_all_rect, take_all_items, [ta_bg, ta_lbl])

	var close_rect := Rect2(1960, 1550, 620, 124)
	var cl_bg := add_tex(modal, "CloseBtnBg", CANCEL_BTN_TEX, close_rect)
	var cl_lbl := add_lbl(modal, "CloseBtnLbl", "关闭柜子", close_rect, "Medium", 44.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(modal, "CloseCabinet", close_rect, finish, [cl_bg, cl_lbl])

	modal.move_child(close_btn, -1)
	street.inspecting_container = true
	Motion.pop_in(modal, 26.0, 0.96, 0.20)
	refresh()


func refresh() -> void:
	for child in contents.get_children():
		contents.remove_child(child)
		child.queue_free()
	var found := false
	for slot in range(street.LOOT.size()):
		if street.LOOT[slot].get("cabinet", "") != cabinet:
			continue
		var kind: String = state.ground_kind(slot)
		if kind.is_empty():
			continue
		found = true
		var row := Control.new()
		row.custom_minimum_size = Vector2(1460, 148)
		contents.add_child(row)

		var card_bg := Panel.new()
		card_bg.position = Vector2.ZERO
		card_bg.size = Vector2(1460, 148)
		card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("f1eff5")
		sb.border_color = Color("c8c3d4")
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(14)
		card_bg.add_theme_stylebox_override("panel", sb)
		row.add_child(card_bg)

		var thumb_bg := Panel.new()
		thumb_bg.clip_contents = true
		thumb_bg.position = Vector2(26, 18)
		thumb_bg.size = Vector2(112, 112)
		thumb_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tb_sb := StyleBoxFlat.new()
		tb_sb.bg_color = Color("e2deec")
		tb_sb.set_corner_radius_all(12)
		thumb_bg.add_theme_stylebox_override("panel", tb_sb)
		row.add_child(thumb_bg)

		var tex: Texture2D = state.ITEM_DEFINITIONS[kind].texture if state.ITEM_DEFINITIONS.has(kind) else null
		if tex != null:
			var texture := TextureRect.new()
			texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			texture.texture = tex
			texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb_bg.add_child(texture)
			texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)

		var item_lbl := add_lbl(row, "Name_%d" % slot, state.item_name(kind), Rect2(168, 34, 920, 80), "Medium", 46.0, 50, COLOR_INK)
		item_lbl.clip_text = true

		var take_rect := Rect2(1130, 25, 290, 98)
		var tk_bg := add_tex(row, "TakeBg_%d" % slot, ACTION_BTN_TEX, take_rect)
		var tk_lbl := add_lbl(row, "TakeLbl_%d" % slot, "拿取", take_rect, "Medium", 38.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
		Helper.make_invisible_btn(row, "Take_%d" % slot, take_rect, take_item.bind(slot), [tk_bg, tk_lbl])

	if not found:
		var empty := Label.new()
		empty.text = "柜子是空的。"
		empty.custom_minimum_size = Vector2(1460, 240)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		Helper.set_label(empty, "Medium", 46.0, 50, COLOR_DIM)
		contents.add_child(empty)


func take_item(slot: int) -> void:
	if not street.can_take(slot) or not state.pick_up_ground(slot):
		SoundEvents.play("ui_error")
		controller.report("无法拿取：检查距离、背包空间和剩余时间。")
		return
	controller.update_surface_pack(true)
	SoundEvents.play("pickup_world")
	controller.report("物资已放入背包。")
	refresh()


func finish() -> void:
	if is_instance_valid(street):
		street.inspecting_container = false
	queue_free()


func take_all_items() -> void:
	var slots: Array = []
	for slot in range(street.LOOT.size()):
		if street.LOOT[slot].get("cabinet", "") == cabinet:
			slots.append(slot)
	var count: int = controller.quick_pickup_slots(slots)
	controller.report("已拾取%d件，未装下的物资保留在柜子中。" % count)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		finish()
