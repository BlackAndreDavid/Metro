extends "res://scripts/ui/psd_viewport_ui.gd"
## PSD-faithful 3840x2160 load.psd save selection modal over start_bg.

const TEX_DIR := "res://assets/textures/ui_load/"
const LAYOUT_PATH := "res://content/load_psd_layout.json"
const COLOR_INK := Color("342b44")
const COLOR_LIGHT := Color("cccccc")
const SLOT_NAMES := ["一", "二", "三"]

var _layout: Dictionary = {}
var _rows_layer: Control
var message: Label


func _ready() -> void:
	_layout = Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(false)
	add_tex(r, "StartBg", "res://assets/textures/ui_start/start_bg.png", Rect2(0, 0, 3840, 2160))
	var dim := ColorRect.new()
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.06, 0.05, 0.09, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	var pb := Helper.rect_from(_layout.get("panel_bg", [857, 490, 2078, 1160]))
	add_tex(r, "PanelBg", TEX_DIR + "panel_bg.png", pb)
	var tb := Helper.rect_from(_layout.get("title_badge", [921, 438, 623, 158]))
	add_tex(r, "TitleBadge", TEX_DIR + "title_badge.png", tb)
	add_lbl(r, "Title", "选择存档", tb, "Medium", 72.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	var cb := Helper.rect_from(_layout.get("close_btn", [2826, 476, 149, 86]))
	var cbg := add_tex(r, "CloseBg", TEX_DIR + "close_btn.png", cb)
	Helper.make_invisible_btn(r, "CloseBtn", cb, func():
		var tr := get_node_or_null("/root/SceneTransition")
		if tr != null: tr.fade_to_scene("res://scenes/ui/main_menu.tscn")
		else: get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	, [cbg])

	_rows_layer = Control.new()
	_rows_layer.name = "SaveRows"
	_rows_layer.size = Vector2(3840, 2160)
	_rows_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_rows_layer)

	message = add_lbl(r, "Message", "", Rect2(1080, 1220, 1700, 68), "Medium", 36.0, 100, Color("b45309"), HORIZONTAL_ALIGNMENT_CENTER)

	var bb := Helper.rect_from(_layout.get("back_btn", [1547, 1392, 746, 139]))
	var bbg := add_tex(r, "BackBg", TEX_DIR + "wide_btn.png", bb)
	var blbl := add_lbl(r, "BackLbl", "返回主菜单", bb, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "BackBtn", bb, func():
		var tr := get_node_or_null("/root/SceneTransition")
		if tr != null: tr.fade_to_scene("res://scenes/ui/main_menu.tscn")
		else: get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	, [bbg, blbl])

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
		var info: Dictionary = GameSession.slot_info(slot)
		var txt := "%s：  空存档" % SLOT_NAMES[i]
		if info.get("invalid", false):
			txt = "%s：  暂时无法读取（原文件保留）" % SLOT_NAMES[i]
		elif not info.is_empty():
			txt = "%s：  %s · 第 %d 天 · %s" % [SLOT_NAMES[i], info.name, info.day, info.station]
		add_lbl(_rows_layer, "SlotLbl_%d" % slot, txt, Rect2(1084, y - 6.0, 1140, 76), "Medium", 48.0, 100, COLOR_INK)

		var br_r := Rect2(rx, y - 31.0, float(bsz[0]), float(bsz[1]))
		if info.is_empty():
			var cr_bg := add_tex(_rows_layer, "CreateBg_%d" % slot, TEX_DIR + "small_btn.png", br_r)
			var cr_lbl := add_lbl(_rows_layer, "CreateLbl_%d" % slot, "创建", br_r, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
			Helper.make_invisible_btn(_rows_layer, "CreateBtn_%d" % slot, br_r, create_dialog.bind(slot), [cr_bg, cr_lbl])
		else:
			if not info.get("invalid", false):
				var br_l := Rect2(lx, y - 31.0, float(bsz[0]), float(bsz[1]))
				var ld_bg := add_tex(_rows_layer, "LoadBg_%d" % slot, TEX_DIR + "small_btn.png", br_l)
				var ld_lbl := add_lbl(_rows_layer, "LoadLbl_%d" % slot, "读取", br_l, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
				Helper.make_invisible_btn(_rows_layer, "LoadBtn_%d" % slot, br_l, load_slot.bind(slot), [ld_bg, ld_lbl])
			var dl_bg := add_tex(_rows_layer, "DelBg_%d" % slot, TEX_DIR + "small_btn.png", br_r)
			var dl_lbl := add_lbl(_rows_layer, "DelLbl_%d" % slot, "删除", br_r, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
			Helper.make_invisible_btn(_rows_layer, "DelBtn_%d" % slot, br_r, delete_dialog.bind(GameSession.slot_path(slot), "栏位 %d" % slot), [dl_bg, dl_lbl])


func create_dialog(slot: int) -> void:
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
	if not GameSession.select_slot(slot):
		message.text = "存档暂时无法读取，原文件已保留。"
		return
	var tr := get_node_or_null("/root/SceneTransition")
	if tr != null:
		tr.fade_to_scene("res://scenes/game/home.tscn")
	else:
		var err := get_tree().change_scene_to_file("res://scenes/game/home.tscn")
		if err != OK:
			message.text = "场景加载失败：" + error_string(err)


func delete_dialog(path: String, caption: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.name = "DeleteSaveConfirmation"
	dialog.title = "确认删除存档"
	dialog.dialog_text = "确定删除%s？栏位将清空。" % caption
	dialog.get_ok_button().text = "确认删除"
	dialog.get_cancel_button().text = "取消"
	dialog.exclusive = true
	dialog.confirmed.connect(func():
		var err := GameSession.delete_save(path)
		message.text = "存档已删除。" if err == OK else "删除失败：" + error_string(err)
		refresh_rows()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
