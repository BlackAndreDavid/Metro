extends "res://scripts/ui/psd_viewport_ui.gd"
## PSD-faithful gameover.psd overlay card.

signal restart_requested

const TEX_DIR := "res://assets/textures/ui_gameover/"
const LAYOUT_PATH := "res://content/gameover_psd_layout.json"


func configure(owner_home: Control) -> void:
	var state: RefCounted = owner_home.state
	var layout := Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)

	var dim := ColorRect.new()
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.05, 0.04, 0.08, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	var cb := Helper.rect_from(layout.get("card_bg", [946, 886, 1756, 388]))
	add_tex(r, "CardBg", TEX_DIR + "card_bg.png", cb)
	var tb := Helper.rect_from(layout.get("title_badge", [1570, 837, 508, 132]))
	add_tex(r, "TitleBadge", TEX_DIR + "title_badge.png", tb)
	add_lbl(r, "Title", "游戏结束", tb, "Bold", 60.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	var reason := str(state.game_over_reason) if not str(state.game_over_reason).is_empty() else "本轮探索结束"
	add_lbl(r, "Reason", reason, Rect2(cb.position.x + 80, cb.position.y + 130, cb.size.x - 160, 120), "Medium", 48.0, 100, Color("352f45"), HORIZONTAL_ALIGNMENT_CENTER)

	var btn_r := Rect2(cb.get_center().x - 210, cb.end.y + 42, 420, 96)
	var btn_bg := Panel.new()
	btn_bg.position = btn_r.position
	btn_bg.size = btn_r.size
	btn_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("342743")
	sb.border_color = Color("cccccc")
	sb.set_border_width_all(3)
	btn_bg.add_theme_stylebox_override("panel", sb)
	r.add_child(btn_bg)
	var rlbl := add_lbl(r, "RestartLbl", "开始新游戏", btn_r, "Medium", 36.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "RestartBtn", btn_r, func(): restart_requested.emit(), [btn_bg, rlbl])
