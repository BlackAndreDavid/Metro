extends "res://scripts/ui/psd_viewport_ui.gd"
## PSD-faithful 3840x2160 load.psd save selection modal over start_bg.

const SoundEvents = preload("res://scripts/core/sound_events.gd")
const LAYOUT_PATH := "res://content/load_psd_layout.json"
const START_BG = preload("res://assets/textures/ui_start/start_bg.png")
const PANEL_BG = preload("res://assets/textures/ui_load/panel_bg.png")
const TITLE_BADGE = preload("res://assets/textures/ui_load/title_badge.png")
const CLOSE_BG = preload("res://assets/textures/ui_load/close_btn.png")
const BACK_BG = preload("res://assets/textures/ui_load/wide_btn.png")
const SLOT_BTN = preload("res://assets/textures/ui_load/small_btn.png")
const COLOR_INK := Color("342b44")
const COLOR_LIGHT := Color("cccccc")
const SLOT_NAMES := ["一", "二", "三"]
const HOME_SCENE_PATH := "res://scenes/game/home.tscn"

var _layout: Dictionary = {}
var _rows_layer: Control
var message: Label
var _loading := false
var _leaving := false


func _ready() -> void:
	_layout = Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(false)
	add_texture(r, "StartBg", START_BG, Rect2(0, 0, 3840, 2160))
	var dim := ColorRect.new()
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.06, 0.05, 0.09, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	var pb := Helper.rect_from(_layout.get("panel_bg", [857, 490, 2078, 1160]))
	add_texture(r, "PanelBg", PANEL_BG, pb)
	var tb := Helper.rect_from(_layout.get("title_badge", [921, 438, 623, 158]))
	add_texture(r, "TitleBadge", TITLE_BADGE, tb)
	add_lbl(r, "Title", "选择存档", tb, "Medium", 72.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	var cb := Helper.rect_from(_layout.get("close_btn", [2826, 476, 149, 86]))
	var close_bg := add_texture(r, "CloseBg", CLOSE_BG, cb)
	Helper.make_invisible_btn(r, "CloseBtn", cb, return_to_menu, [close_bg])

	_rows_layer = Control.new()
	_rows_layer.name = "SaveRows"
	_rows_layer.size = Vector2(3840, 2160)
	_rows_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_rows_layer)

	message = add_lbl(r, "Message", "", Rect2(1080, 1220, 1700, 68), "Medium", 36.0, 100, Color("b45309"), HORIZONTAL_ALIGNMENT_CENTER)

	var bb := Helper.rect_from(_layout.get("back_btn", [1547, 1392, 746, 139]))
	var back_bg := add_texture(r, "BackBg", BACK_BG, bb)
	var back_lbl := add_lbl(r, "BackLbl", "返回主菜单", bb, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "BackBtn", bb, return_to_menu, [back_bg, back_lbl])

	# Keep CloseBtn above SaveRows/BackBg so clicks are never intercepted
	r.move_child(r.get_node("CloseBtn"), -1)

	refresh_rows()


func refresh_rows() -> void:
	for ch in _rows_layer.get_children():
		_rows_layer.remove_child(ch)
		ch.queue_free()
	var ys: Array = _layout.get("slots_y", [663, 832, 1003])
	var bsz: Array = _layout.get("action_btn_size", [253, 139])
	var rx := float(_layout.get("action_btn_right_x", 2549))
	var lx := float(_layout.get("action_btn_left_x", 2268))

	for i in range(3):
		var slot := i + 1
		var y := float(ys[i])
		var info: Dictionary = GameSession.slot_summary(slot)
		var txt := "%s：  空存档" % SLOT_NAMES[i]
		if info.get("invalid", false):
			txt = "%s：  暂时无法读取（原文件保留）" % SLOT_NAMES[i]
		elif not info.is_empty():
			txt = "%s：  %s · 第 %d 天 · %s" % [SLOT_NAMES[i], info.name, info.day, info.station]
		add_lbl(_rows_layer, "SlotLbl_%d" % slot, txt, Rect2(1084, y - 6.0, 1140, 76), "Medium", 48.0, 100, COLOR_INK)

		var br_r := Rect2(rx, y - 31.0, float(bsz[0]), float(bsz[1]))
		if info.is_empty():
			var create_bg := add_texture(_rows_layer, "CreateBg_%d" % slot, SLOT_BTN, br_r)
			var create_lbl := add_lbl(_rows_layer, "CreateLbl_%d" % slot, "创建", br_r, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
			Helper.make_invisible_btn(_rows_layer, "CreateBtn_%d" % slot, br_r, create_dialog.bind(slot), [create_bg, create_lbl])
		else:
			if not info.get("invalid", false):
				var br_l := Rect2(lx, y - 31.0, float(bsz[0]), float(bsz[1]))
				var load_bg := add_texture(_rows_layer, "LoadBg_%d" % slot, SLOT_BTN, br_l)
				var load_lbl := add_lbl(_rows_layer, "LoadLbl_%d" % slot, "读取", br_l, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
				Helper.make_invisible_btn(_rows_layer, "LoadBtn_%d" % slot, br_l, load_slot.bind(slot), [load_bg, load_lbl])
			var delete_bg := add_texture(_rows_layer, "DelBg_%d" % slot, SLOT_BTN, br_r)
			var delete_lbl := add_lbl(_rows_layer, "DelLbl_%d" % slot, "删除", br_r, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
			Helper.make_invisible_btn(_rows_layer, "DelBtn_%d" % slot, br_r, delete_dialog.bind(GameSession.slot_path(slot), "栏位 %d" % slot), [delete_bg, delete_lbl])


func create_dialog(slot: int) -> void:
	if _loading or _leaving:
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "创建基地 · 栏位 %d" % slot
	dialog.dialog_text = "基地名称（1–24 字）"
	var name_input := LineEdit.new()
	name_input.max_length = 24
	name_input.placeholder_text = "输入基地名称"
	name_input.position = Vector2(12, 52)
	name_input.custom_minimum_size = Vector2(330, 40)
	dialog.min_size = Vector2i(360, 160)
	dialog.add_child(name_input)
	dialog.get_ok_button().disabled = true
	name_input.text_changed.connect(func(value): dialog.get_ok_button().disabled = value.strip_edges().is_empty())
	dialog.confirmed.connect(func():
		var err := GameSession.create_slot(slot, name_input.text)
		SoundEvents.result("save_create", err == OK)
		if err != OK:
			message.text = "创建失败：" + error_string(err)
		else:
			load_slot(slot)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	name_input.grab_focus()


func load_slot(slot: int) -> void:
	if _loading or _leaving:
		return
	if not GameSession.select_slot(slot):
		message.text = "存档暂时无法读取，原文件已保留。"
		return
	_loading = true
	message.text = "正在加载车厢…"
	var tr := get_node_or_null("/root/SceneTransition")
	var error: Error
	if tr != null and DisplayServer.get_name() != "headless":
		var assets_ready: bool = await tr.wait_for_cabin_assets()
		if _leaving or not is_inside_tree():
			return
		if not assets_ready:
			load_failed("车厢资源加载失败，请重试。")
			return
		error = await tr.fade_to_scene(HOME_SCENE_PATH)
	else:
		error = get_tree().change_scene_to_file(HOME_SCENE_PATH)
	if error != OK and not _leaving:
		load_failed("场景加载失败：" + error_string(error))


func load_failed(reason: String) -> void:
	GameSession.cancel_selection()
	_loading = false
	message.text = reason


func return_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	if _loading:
		GameSession.cancel_selection()
	var tr := get_node_or_null("/root/SceneTransition")
	if tr != null: tr.fade_to_scene("res://scenes/ui/main_menu.tscn")
	else: get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func delete_dialog(path: String, caption: String) -> void:
	if _loading or _leaving:
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "DeleteSaveConfirmation"
	dialog.title = "确认删除存档"
	dialog.dialog_text = "确定删除%s？栏位将清空。" % caption
	dialog.get_ok_button().text = "确认删除"
	dialog.get_cancel_button().text = "取消"
	dialog.exclusive = true
	dialog.confirmed.connect(func():
		var err := GameSession.delete_save(path)
		SoundEvents.result("save_delete", err == OK)
		message.text = "存档已删除。" if err == OK else "删除失败：" + error_string(err)
		refresh_rows()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
