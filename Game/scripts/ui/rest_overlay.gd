extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent carriage-rest_save.psd overlay WITH dark dim scrim preserved (user explicitly requested!).

signal closed
signal slept

const TEX_DIR := "res://assets/textures/ui_rest/"
const LAYOUT_PATH := "res://content/rest_psd_layout.json"
const COLOR_INK := Color("342b44")
const COLOR_LIGHT := Color("cccccc")

var home: Control
var state: RefCounted
var _layout: Dictionary = {}


func configure(owner_home: Control) -> void:
	home = owner_home
	state = owner_home.state
	_layout = Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)

	# Preserve dark dim overlay mask (matches 图层 0 MULTIPLY scrim in carriage-rest_save.psd)
	var dim := ColorRect.new()
	dim.name = "DarkMask"
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.06, 0.05, 0.09, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	var pb := Helper.rect_from(_layout.get("panel_bg", [1188, 497, 1432, 812]))
	add_tex(r, "PanelBg", TEX_DIR + "panel_bg.png", pb)
	var tb := Helper.rect_from(_layout.get("title_badge", [1242, 473, 428, 114]))
	add_tex(r, "TitleBadge", TEX_DIR + "title_badge.png", tb)
	add_lbl(r, "Title", "休息存档", tb, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	var cb := Helper.rect_from(_layout.get("close_btn", [2529, 500, 106, 63]))
	var cbg := add_tex(r, "CloseBg", TEX_DIR + "close_btn.png", cb)
	Helper.make_invisible_btn(r, "CloseBtn", cb, func(): closed.emit(), [cbg])

	var after: Dictionary = state.survival_after_day()
	add_lbl(r, "WaterL", "今日已饮水" if state.drank_today else "今日未饮水", Rect2(1358, 609, 520, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(r, "WaterR", "结算后连续未喝水 %d/2 天" % int(after.days_without_water), Rect2(1900, 609, 600, 48), "Medium", 36.0, 100, COLOR_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	add_lbl(r, "FoodL", "今日已进食" if state.ate_today else "今日未进食", Rect2(1358, 672, 520, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(r, "FoodR", "结算后连续未进食 %d/3 天" % int(after.days_without_food), Rect2(1900, 672, 600, 48), "Medium", 36.0, 100, COLOR_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	add_lbl(r, "DebtL", "待还欠费 %s 度" % home.energy_text(state.debt), Rect2(1358, 735, 520, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(r, "DebtR", "结算后连续欠费 %d/2 天" % int(after.days_in_debt), Rect2(1900, 735, 600, 48), "Medium", 36.0, 100, COLOR_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	add_lbl(r, "DateInfo", "醒来日期：%s" % state.date_text(1), Rect2(1358, 860, 1140, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(r, "PowerInfo", "车厢耗电 %d 度/天 · 次日电量 %s 度" % [int(state.daily_power_cost()), home.energy_text(state.overnight_power())], Rect2(1358, 1064, 1140, 48), "Medium", 36.0, 100, COLOR_INK)

	var sb := Helper.rect_from(_layout.get("sleep_btn", [1628, 1118, 509, 99]))
	var sbg := add_tex(r, "SleepBg", TEX_DIR + "sleep_btn.png", sb)
	var slbl := add_lbl(r, "SleepLbl", "睡到下一天并保存", sb, "Medium", 36.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "SleepBtn", sb, func(): slept.emit(), [sbg, slbl])

	if not state.drank_today or not state.ate_today or state.debt > 0.0:
		var wb := Helper.rect_from(_layout.get("warn_badge", [2019, 1088, 219, 59]))
		add_tex(r, "WarnBadge", TEX_DIR + "warn_badge.png", wb)
		var wtxt := "必须喝水 ！" if not state.drank_today else ("注意进食 ！" if not state.ate_today else "注意欠费 ！")
		add_lbl(r, "WarnLbl", wtxt, wb, "Medium", 24.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	r.move_child(r.get_node("CloseBtn"), -1)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
