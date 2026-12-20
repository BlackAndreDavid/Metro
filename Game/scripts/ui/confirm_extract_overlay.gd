extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent real_scene_confirm.psd overlay (ONLY confirm popup above live exploration!).

signal confirmed
signal canceled

const TEX_DIR := "res://assets/textures/ui_hud/"
const LAYOUT_PATH := "res://content/hud_psd_layout.json"


func configure(station_name: String, body_text: String = "") -> void:
	var layout := Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)

	var dim := ColorRect.new()
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.05, 0.04, 0.08, 0.50)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	var cb := Helper.rect_from(layout.get("confirm_bg", [1305, 512, 1237, 773]))
	add_tex(r, "ConfirmBg", TEX_DIR + "confirm_bg.png", cb)
	var tb := Helper.rect_from(layout.get("confirm_title_badge", [1644, 501, 539, 115]))
	add_tex(r, "TitleBadge", TEX_DIR + "confirm_title_badge.png", tb)
	add_lbl(r, "Title", "从 %s 撤离" % station_name, tb, "Medium", 48.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	var msg := body_text if not body_text.is_empty() else "从 %s 返回车厢？" % station_name
	var body := add_lbl(r, "Body", msg, Rect2(cb.position.x + 84, 690, cb.size.x - 168, 300), "Medium", 48.0, 100, Color("342b44"), HORIZONTAL_ALIGNMENT_CENTER)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var ok_r := Helper.rect_from(layout.get("confirm_btn_ok", [1525, 1072, 281, 98]))
	var ok_bg := add_tex(r, "OkBg", TEX_DIR + "confirm_btn_ok.png", ok_r)
	var ok_lbl := add_lbl(r, "OkLbl", "确认", ok_r, "Medium", 36.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "OkBtn", ok_r, func(): confirmed.emit(), [ok_bg, ok_lbl])

	var no_r := Helper.rect_from(layout.get("confirm_btn_cancel", [2031, 1071, 281, 98]))
	var no_bg := add_tex(r, "CancelBg", TEX_DIR + "confirm_btn.png", no_r)
	var no_lbl := add_lbl(r, "CancelLbl", "继续探索", no_r, "Medium", 36.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "CancelBtn", no_r, func(): canceled.emit(), [no_bg, no_lbl])
