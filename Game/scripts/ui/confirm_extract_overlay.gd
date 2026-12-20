extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent real_scene_confirm.psd overlay (extraction & reusable PSD confirmation modal).

signal confirmed
signal canceled

const Motion = preload("res://scripts/ui/ui_motion.gd")
const TEX_DIR := "res://assets/textures/ui_hud/"
const LAYOUT_PATH := "res://content/hud_psd_layout.json"

var close_on_escape := false
var ok_btn: Button
var cancel_btn: Button


func get_ok_button() -> Button:
	return ok_btn


func get_cancel_button() -> Button:
	return cancel_btn


func configure(station_name: String, body_text: String = "") -> void:
	var msg := body_text if not body_text.is_empty() else "从 %s 返回车厢？" % station_name
	configure_dialog("从 %s 撤离" % station_name, msg, "确认", "继续探索")


func configure_dialog(title_text: String, body_text: String, ok_text: String = "确认", cancel_text: String = "取消") -> void:
	var layout := Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.05, 0.04, 0.08, 0.50)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	var modal := Control.new()
	modal.name = "Modal"
	modal.size = Vector2(3840, 2160)
	modal.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_child(modal)

	var cb := Helper.rect_from(layout.get("confirm_bg", [1305, 512, 1237, 773]))
	add_tex(modal, "ConfirmBg", TEX_DIR + "confirm_bg.png", cb)
	var tb := Helper.rect_from(layout.get("confirm_title_badge", [1644, 501, 539, 115]))
	add_tex(modal, "TitleBadge", TEX_DIR + "confirm_title_badge.png", tb)
	add_lbl(modal, "Title", title_text, tb, "Medium", 48.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	var body := add_lbl(modal, "Body", body_text, Rect2(cb.position.x + 84, 690, cb.size.x - 168, 300), "Medium", 48.0, 100, Color("342b44"), HORIZONTAL_ALIGNMENT_CENTER)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var ok_r := Helper.rect_from(layout.get("confirm_btn_ok", [1525, 1072, 281, 98]))
	var ok_bg := add_tex(modal, "OkBg", TEX_DIR + "confirm_btn_ok.png", ok_r)
	var ok_lbl := add_lbl(modal, "OkLbl", ok_text, ok_r, "Medium", 36.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	ok_btn = Helper.make_invisible_btn(modal, "OkBtn", ok_r, func(): confirmed.emit(), [ok_bg, ok_lbl])

	var no_r := Helper.rect_from(layout.get("confirm_btn_cancel", [2031, 1071, 281, 98]))
	var no_bg := add_tex(modal, "CancelBg", TEX_DIR + "confirm_btn.png", no_r)
	var no_lbl := add_lbl(modal, "CancelLbl", cancel_text, no_r, "Medium", 36.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	cancel_btn = Helper.make_invisible_btn(modal, "CancelBtn", no_r, func(): canceled.emit(), [no_bg, no_lbl])

	Motion.pop_in(modal, 26.0, 0.96, 0.20)


func _unhandled_input(event: InputEvent) -> void:
	if close_on_escape and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		canceled.emit()
