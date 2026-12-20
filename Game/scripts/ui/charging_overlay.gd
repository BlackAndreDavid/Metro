extends "res://scripts/ui/psd_viewport_ui.gd"
## Transparent carriage-charging.psd overlay (ONLY modal card & buttons above the live carriage!).
## Handles both station vehicle charging (show_charger) and in-car battery charging (show_battery_charger).

signal closed

const TEX_DIR := "res://assets/textures/ui_charging/"
const LAYOUT_PATH := "res://content/charging_psd_layout.json"
const COLOR_INK := Color("342b44")
const COLOR_LIGHT := Color("cccccc")

var home: Control
var state: RefCounted
var battery_mode := false
var _layout: Dictionary = {}
var _body: Control
var _warn_badge: TextureRect
var _warn_lbl: Label


func configure(owner_home: Control, is_battery: bool = false, message: String = "") -> void:
	home = owner_home
	state = owner_home.state
	battery_mode = is_battery
	_layout = Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)

	var pb := Helper.rect_from(_layout.get("panel_bg", [1595, 581, 1034, 581]))
	add_tex(r, "PanelBg", TEX_DIR + "panel_bg.png", pb)
	var tb := Helper.rect_from(_layout.get("title_badge", [1566, 557, 428, 115]))
	add_tex(r, "TitleBadge", TEX_DIR + "title_badge.png", tb)
	add_lbl(r, "Title", "电池充电" if battery_mode else "车辆充电", tb, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	var cb := Helper.rect_from(_layout.get("close_btn", [2542, 583, 106, 63]))
	var cbg := add_tex(r, "CloseBg", TEX_DIR + "close_btn.png", cb)
	Helper.make_invisible_btn(r, "CloseBtn", cb, func(): closed.emit(), [cbg])

	_body = Control.new()
	_body.name = "Body"
	_body.size = Vector2(3840, 2160)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_body)

	var wb := Helper.rect_from(_layout.get("warn_badge", [2360, 959, 218, 59]))
	_warn_badge = add_tex(r, "WarnBadge", TEX_DIR + "warn_badge.png", wb)
	_warn_lbl = add_lbl(r, "WarnLabel", "", wb, "Medium", 24.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	_warn_badge.visible = false
	_warn_lbl.visible = false

	# Keep CloseBtn above Body/WarnBadge so clicks are never intercepted
	r.move_child(r.get_node("CloseBtn"), -1)

	refresh(message)


func _energy(v: float) -> String:
	return home.energy_text(v) if home != null and home.has_method("energy_text") else str(snappedf(v, 0.1))


func refresh(message: String = "") -> void:
	for ch in _body.get_children():
		_body.remove_child(ch)
		ch.queue_free()
	_warn_badge.visible = false
	_warn_lbl.visible = false

	if battery_mode:
		_render_battery(message)
	else:
		_render_vehicle(message)


func _render_vehicle(message: String) -> void:
	var supply: float = state.charger_stock(state.station)
	var limit: float = state.car_charge_limit()
	var top_txt := "今日停电，充电站暂停。" if state.is_blackout() else ("本站今日剩余 %s 度" % _energy(supply))
	add_lbl(_body, "StockLbl", top_txt, Rect2(1683, 693, 860, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(_body, "PowerLbl", "车内电源 %s / %d 度" % [_energy(state.car_power), int(state.CAR_CAPACITY)], Rect2(1683, 766, 860, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(_body, "AcctLbl", "账户 %s 度 · 欠费 %s 度" % [_energy(state.account), _energy(state.debt)], Rect2(1683, 839, 860, 48), "Medium", 36.0, 100, COLOR_INK)
	if not message.is_empty():
		add_lbl(_body, "MsgLbl", message, Rect2(1683, 906, 860, 48), "Medium", 36.0, 100, Color("b45309"))

	var btns: Array = _layout.get("action_btns", [[1676, 986, 281, 98], [1973, 986, 281, 98], [2268, 986, 281, 98]])
	var specs := [
		["充 30 度", 30.0],
		["充 100 度", 100.0],
		["充 %s 度" % _energy(limit), limit],
	]
	for i in range(mini(btns.size(), specs.size())):
		var br := Helper.rect_from(btns[i])
		var amt: float = float(specs[i][1])
		var enabled: bool = amt > 0.0 and amt <= limit
		var bg := add_tex(_body, "BtnBg_%d" % i, TEX_DIR + "action_btn.png", br)
		bg.modulate = Color.WHITE if enabled else Color(1, 1, 1, 0.45)
		var blbl := add_lbl(_body, "BtnLbl_%d" % i, str(specs[i][0]), br, "Medium", 36.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
		if enabled:
			Helper.make_invisible_btn(_body, "Btn_%d" % i, br, func():
				var prev: float = state.debt
				var got: float = state.charge_car(amt)
				var note := " · 新增欠费 %s 度" % _energy(state.debt - prev) if state.debt > prev else ""
				refresh("已充入 %s 度%s" % [_energy(got), note] if got > 0.0 else "当前无法充电。")
			, [bg, blbl])
	var shortfall: float = state.credit_shortfall(limit)
	if limit > 0.0 and shortfall > 0.0:
		_warn_lbl.text = "将欠费 %s 度" % _energy(shortfall)
		_warn_badge.visible = true
		_warn_lbl.visible = true


func _render_battery(message: String) -> void:
	add_lbl(_body, "InfoLbl", "半电补满 1 度 · 空电 2 度（当前车电 %s 度）" % _energy(state.car_power), Rect2(1683, 693, 920, 52), "Medium", 36.0, 100, COLOR_INK)
	var y := 768.0
	var cells := [{"title": "手电筒电池", "id": state.NO_CELL, "charge": state.installed_charge}]
	var idx := 0
	for entry in state.inventory:
		if entry.kind == "aaa":
			idx += 1
			cells.append({"title": "备用电池 %d" % idx, "id": int(entry.id), "charge": int(entry.charge)})
	for c in cells:
		if y > 960.0:
			break
		var chg := int(c.charge)
		var txt := "%s · %s" % [c.title, ("未装入" if chg == state.NO_CELL else "%d%%" % chg)]
		add_lbl(_body, "Cell_%d" % int(c.id), txt, Rect2(1683, y, 560, 52), "Medium", 36.0, 100, COLOR_INK)
		var cost: float = state.battery_fill_cost(chg)
		var enabled: bool = cost > 0.0 and state.car_power >= cost
		var br := Rect2(2268, y - 6, 281, 66)
		var bg := add_tex(_body, "BatBg_%d" % int(c.id), TEX_DIR + "action_btn.png", br)
		bg.modulate = Color.WHITE if enabled else Color(1, 1, 1, 0.45)
		var btlbl := add_lbl(_body, "BatLbl_%d" % int(c.id), ("充满 %s度" % _energy(cost)) if cost > 0.0 else "无需充电", br, "Medium", 36.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
		if enabled:
			var bid := int(c.id)
			Helper.make_invisible_btn(_body, "BatBtn_%d" % bid, br, func():
				var problem: String = state.recharge_battery(bid)
				refresh("电池已充满。" if problem.is_empty() else problem)
			, [bg, btlbl])
		y += 72.0
	if not message.is_empty():
		add_lbl(_body, "MsgLbl", message, Rect2(1683, 1018, 860, 48), "Medium", 36.0, 100, Color("b45309"))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
