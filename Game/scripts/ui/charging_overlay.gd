extends "res://scripts/ui/psd_viewport_ui.gd"

const SoundEvents = preload("res://scripts/core/sound_events.gd")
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
var _cell_page := 0
var _emergency := false
var _destination := ""
var _requested := 0.0


func configure(owner_home: Control, is_battery: bool = false, message: String = "", destination: String = "") -> void:
	home = owner_home
	state = owner_home.state
	battery_mode = is_battery
	_destination = destination
	_emergency = not destination.is_empty()
	_layout = Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(true)

	var pb := Helper.rect_from(_layout.get("panel_bg", [1595, 581, 1034, 581]))
	add_tex(r, "PanelBg", TEX_DIR + "panel_bg.png", pb)
	var tb := Helper.rect_from(_layout.get("title_badge", [1566, 557, 428, 115]))
	add_tex(r, "TitleBadge", TEX_DIR + "title_badge.png", tb)
	add_lbl(r, "Title", "", tb, "Medium", 48.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)

	add_panel_close(r, pb, func(): closed.emit())

	_body = Control.new()
	_body.name = "Body"
	_body.size = Vector2(3840, 2160)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_body)

	var wb := Rect2(2250, 906, 305, 58)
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

	var title := root3840.get_node("Title") as Label
	title.text = "应急补电" if _emergency else ("电池充电" if battery_mode else "车辆充电")
	if _destination.is_empty():
		_action("SwitchPower", "返回" if _emergency else "应急补电", Rect2(2240, 594, 245, 78), _switch_power)
		if not _emergency and (not battery_mode or state.has_charger(state.station)):
			_action("SwitchBattery", "车辆充电" if battery_mode else "电池充电", Rect2(2000, 594, 225, 78), _switch_battery)
	if _emergency:
		_render_emergency()
	elif battery_mode:
		_render_battery(message)
	else:
		_render_vehicle(message)

func _action(id: String, caption: String, bounds: Rect2, callback: Callable, enabled := true) -> void:
	var bg := add_tex(_body, id + "Bg", TEX_DIR + "action_btn.png", bounds)
	bg.modulate.a = 1.0 if enabled else 0.45
	var caption_label := add_lbl(_body, id + "Text", caption, bounds, "Medium", 36.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	if enabled:
		Helper.make_invisible_btn(_body, id, bounds, callback, [bg, caption_label])

func _switch_battery() -> void:
	battery_mode = not battery_mode
	refresh()

func _page_cells(step: int) -> void:
	_cell_page += step
	refresh()

func _switch_power() -> void:
	_emergency = not _emergency
	var step: float = state.travel_cost_per_stop()
	_requested = step - state.car_power if state.car_power < step else step
	refresh()

func _adjust_amount(delta: float) -> void:
	_requested += delta
	refresh()

func _render_emergency() -> void:
	var route := not _destination.is_empty()
	var available: float = state.CAR_CAPACITY - state.car_power
	if route: _requested = state.route_shortfall(_destination)
	var quote: Dictionary = state.emergency_quote(_requested)
	if quote.is_empty():
		add_lbl(_body, "Full", "当前无需补电。", Rect2(1683, 770, 870, 56), "Medium", 40, 25, COLOR_INK)
		return
	_requested = quote.amount
	var heading := "前往%s还需 %s 度" % [_destination, _energy(_requested)] if route else "车电 %s / %d 度" % [_energy(state.car_power), state.CAR_CAPACITY]
	add_lbl(_body, "Remaining", heading, Rect2(1683, 696, 890, 55), "Medium", 40, 25, COLOR_INK)
	var price := "双倍电价  ·  补 %s 度，支付 %s 度" % [_energy(_requested), _energy(quote.cost)]
	add_lbl(_body, "Price", price, Rect2(1683, 784, 890, 52), "Medium", 40, 25, COLOR_INK)
	var balance := "账户余额 %s 度" % _energy(state.account)
	if quote.debt > 0: balance += "  ·  新增欠费 %s 度" % _energy(quote.debt)
	add_lbl(_body, "Balance", balance, Rect2(1683, 866, 890, 52), "Medium", 36, 25, COLOR_INK)
	var rects: Array = _layout.action_btns
	if route:
		_action("Cancel", "取消", Helper.rect_from(rects[0]), closed.emit)
	else:
		var less := minf(10.0, _requested - 1.0)
		var more := minf(10.0, available - _requested)
		_action("Less", "− %s 度" % _energy(less if less > 0 else 10.0), Helper.rect_from(rects[0]), _adjust_amount.bind(-less), less > 0)
		_action("More", "＋ %s 度" % _energy(more if more > 0 else 10.0), Helper.rect_from(rects[1]), _adjust_amount.bind(more), more > 0)
	_action("BuyPower", "确认补电", Helper.rect_from(rects[2]), _buy_power.bind(quote))

func _buy_power(quote: Dictionary) -> void:
	var amount: float = _requested if _destination.is_empty() else state.route_shortfall(_destination)
	if not _emergency or state.emergency_quote(amount) != quote:
		refresh()
		return
	var got: float = state.buy_emergency_power(amount)
	SoundEvents.result("charge_car", got > 0.0)
	if got <= 0: return
	_emergency = false
	if not _destination.is_empty():
		closed.emit()
	else:
		refresh("已补入 %s 度，支付 %s 度。" % [_energy(got), _energy(quote.cost)])


func _charge_amount(amt: float) -> void:
	var prev: float = state.debt
	var got: float = state.charge_car(amt)
	SoundEvents.result("charge_car", got > 0.0)
	var note := " · 新增欠费 %s 度" % _energy(state.debt - prev) if state.debt > prev else ""
	refresh("已充入 %s 度%s" % [_energy(got), note] if got > 0.0 else "当前无法充电。")


func _update_warn_badge(target_amt: float) -> void:
	var shortfall: float = state.credit_shortfall(target_amt)
	if target_amt > 0.0 and shortfall > 0.0:
		_warn_lbl.text = "将欠费 %s 度" % _energy(shortfall)
		_warn_badge.visible = true
		_warn_lbl.visible = true
	else:
		_warn_badge.visible = false
		_warn_lbl.visible = false


func _render_vehicle(message: String) -> void:
	var supply: float = state.charger_stock(state.station)
	var limit: float = state.car_charge_limit()
	var top_txt := "今日停电，充电站暂停。" if state.is_blackout() else ("本站今日剩余 %s 度" % _energy(supply))
	add_lbl(_body, "StockLbl", top_txt, Rect2(1683, 693, 860, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(_body, "PowerLbl", "车内电源 %s / %d 度" % [_energy(state.car_power), int(state.CAR_CAPACITY)], Rect2(1683, 766, 860, 48), "Medium", 36.0, 100, COLOR_INK)
	add_lbl(_body, "AcctLbl", "账户 %s 度 · 欠费 %s 度" % [_energy(state.account), _energy(state.debt)], Rect2(1683, 839, 860, 48), "Medium", 36.0, 100, COLOR_INK)
	if not message.is_empty():
		add_lbl(_body, "MsgLbl", message, Rect2(1683, 906, 555, 48), "Medium", 30.0, 0, Color("b45309"))

	var btns: Array = _layout.get("action_btns", [[1676, 986, 281, 98], [1973, 986, 281, 98], [2268, 986, 281, 98]])
	var preset_specs := [
		[0, "充 30 度", 30.0],
		[1, "充 100 度", 100.0],
		[2, "充 %s 度" % _energy(limit), limit],
	]
	for spec in preset_specs:
		var idx: int = int(spec[0])
		if idx >= btns.size():
			continue
		var br := Helper.rect_from(btns[idx])
		var amt: float = float(spec[2])
		var enabled: bool = amt > 0.0 and amt <= limit
		var bg := add_tex(_body, "BtnBg_%d" % idx, TEX_DIR + "action_btn.png", br)
		bg.modulate = Color.WHITE if enabled else Color(1, 1, 1, 0.45)
		var blbl := add_lbl(_body, "BtnLbl_%d" % idx, str(spec[1]), br, "Medium", 36.0, 25, COLOR_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
		if enabled:
			Helper.make_invisible_btn(_body, "Btn_%d" % idx, br, func(): _charge_amount(amt), [bg, blbl])

	_update_warn_badge(limit)


func _render_battery(message: String) -> void:
	add_lbl(_body, "InfoLbl", "半电补满 1 度 · 空电 2 度（当前车电 %s 度）" % _energy(state.car_power), Rect2(1683, 693, 920, 52), "Medium", 36.0, 100, COLOR_INK)
	var y := 768.0
	var cells: Array = state.rechargeable_cells()
	if cells.is_empty():
		add_lbl(_body, "Empty", "没有可充电的七号电池。", Rect2(1683, y, 860, 52), "Medium", 36, 25, COLOR_INK)
	_cell_page = clampi(_cell_page, 0, maxi(0, (cells.size()-1)/3))
	if cells.size() > 3:
		_action("PrevCells", "上一页", Rect2(2170, 1020, 180, 66), _page_cells.bind(-1), _cell_page > 0)
		_action("NextCells", "下一页", Rect2(2360, 1020, 180, 66), _page_cells.bind(1), (_cell_page+1)*3 < cells.size())
	for c in cells.slice(_cell_page*3, _cell_page*3+3):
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
				SoundEvents.result("charge_battery", problem.is_empty())
				refresh("电池已充满。" if problem.is_empty() else problem)
			, [bg, btlbl])
		y += 72.0
	if not message.is_empty():
		add_lbl(_body, "MsgLbl", message, Rect2(1683, 1018, 475, 48), "Medium", 32.0, 0, Color("b45309"))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
