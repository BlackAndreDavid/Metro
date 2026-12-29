extends "res://scripts/ui/ui_builder.gd"

const SoundEvents = preload("res://scripts/core/sound_events.gd")

const State = preload("res://scripts/cabin_state.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const CargoGrid = preload("res://scripts/cargo_grid.gd")
const SurfaceBlock = preload("res://scripts/exploration/authored_surface.gd")
const StreetDistrict = preload("res://scripts/exploration/street_district.gd")
const AutoRepair = preload("res://scripts/auto_repair.gd")
const BACKDROP = preload("res://scenes/game/home_backdrop.tscn")
const CABIN_ARTWORK = preload("res://scenes/exploration/authored/cabin_artwork.tscn")
const SETTINGS = preload("res://scenes/ui/settings_panel.tscn")
const AUTHORED_EXPLORATION_PATH := "res://scenes/exploration/authored/exploration.tscn"
const STREET_DISTRICT_PATH := "res://scenes/exploration/authored/street_district.tres"

const RADIATION := ["", "低", "中", "高"]
const NO_AUTHORED_STREET := "本站暂无可探索的街景。"

var state: State
var font: Font
var view: Control
var screen := ""
var selection: Dictionary = {}
var grids: Array[Control] = []
var status: Label
var time_label: Label
var map_scene: Control
var trade_supplies := false
var loadout: Dictionary = {}
var save_path: String
var pointer_position := Vector2.ZERO
var surface_block: SurfaceBlock
var surface_pack: Control
var surface_location: Label
var surface_prompt: Label
var flashlight_button: Button
var battery_panel: Control
var battery_slot_open := false
var wrench_button: Button
var vehicle_panel: Control
var home_backdrop: Control
var settings_panel: CanvasLayer
var settings_paused_clock := false
var settings_was_paused := false
var story_settings_hidden := false
var focused_carriage := 0
var use_authored_cabin := true
var _pending_cabin_message := ""
var active_overlay_ui: Control
var _saved_cabin_view: Dictionary = {}
var _loaded_pages: Dictionary[String, PackedScene] = {}
var _street_district: StreetDistrict
var _authored_station_scenes: Dictionary = {}
var story: Node
const Quests = preload("res://scripts/core/quest_system.gd")
const QuestToast = preload("res://scripts/ui/quest_toast.gd")
var quest_toast := QuestToast.new()

func _bind_quests() -> void:
	quest_toast.reset()
	Quests.sync(state, false)
	if not state.quest_progress_changed.is_connected(_sync_quests):
		state.quest_progress_changed.connect(_sync_quests)

func _sync_quests() -> void:
	quest_toast.enqueue(Quests.sync(state))

func _ready() -> void:
	font = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
	var ui_theme := Theme.new()
	ui_theme.default_font = font
	theme = ui_theme
	var directory := OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")
	save_path = directory.path_join("saves/cabin_slot.json")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--save-file="):
			save_path = argument.trim_prefix("--save-file=")
	if not GameSession.active_save_path.is_empty():
		save_path = GameSession.active_save_path
	var tester:=get_node_or_null("/root/MetroTesterBridge")
	if tester!=null and tester.testing and not save_path.begins_with(tester.session_directory):save_path=tester.session_directory.path_join("live.json")
	if get_meta("content_preview",false): save_path = "user://content_preview/session_%d.json" % Time.get_ticks_usec()
	state = GameSession.take_selected_state(save_path)
	var loaded := state != null
	var has_save := loaded or FileAccess.file_exists(save_path)
	if not loaded:
		state = State.new()
		loaded = state.load_cabin(save_path, Rail.STATIONS.keys())
	story = preload("res://scripts/dialogue/director.gd").new()
	story.name = "Dialogue"
	add_child(story)
	story.setup(self)
	add_child(quest_toast)
	_bind_quests()
	if not state.game_over_reason.is_empty():
		show_game_over()
	elif not FileAccess.file_exists(save_path + ".rules_seen"):
		show_rules("读取存档失败，已开始新游戏。" if has_save and not loaded else "")
	else:
		show_cabin("读取存档失败，已开始新游戏。" if has_save and not loaded else "")

var sheet_delay := 0.0

func _process(delta: float) -> void:
	if not OS.has_feature("template"):
		sheet_delay -= delta
		if sheet_delay <= 0.0 and not get_viewport().gui_is_dragging():
			sheet_delay = 1.5
			var previous_error := State.ItemCatalog.sheet_error
			if state.reload_item_sheet():
				get_tree().call_group("item_sheet_views", "refresh_item_sheet")
			elif not State.ItemCatalog.sheet_error.is_empty() and previous_error != State.ItemCatalog.sheet_error:
				report("物品表未更新：" + State.ItemCatalog.sheet_error)
	if screen == "surface" and story and story.ui.blocking: return
	if screen == "surface" and not check_trip_timeout():
		update_trip_clock()
		var charge := state.installed_charge
		var was_lit := state.flashlight_on
		if is_instance_valid(surface_block): surface_block.auto_manage_flashlight()
		else: state.flashlight_on = false
		state.tick_flashlight(delta)
		if was_lit != state.flashlight_on:
			if was_lit and state.installed_charge <= 0: SoundEvents.play("flashlight_empty")
			refresh_surface_light()
			report("光照充足，手电已自动关闭。" if state.installed_charge > 0 else "手电筒电池已耗尽。")
		elif charge != state.installed_charge:
			refresh_equipment()

func _input(event: InputEvent) -> void:
	if story and story.handle(event):
		get_viewport().set_input_as_handled()
		return
	if story and story.ui.blocking: return
	if event is InputEventMouse:
		pointer_position = event.position
	if event is InputEventMouseButton and event.pressed and not selection.is_empty():
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			rotate_selection()
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F11:
		var window := get_window()
		window.mode = Window.MODE_MAXIMIZED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif event.physical_keycode == KEY_E and screen == "surface" and is_instance_valid(surface_block):
		if not check_trip_timeout() and not is_instance_valid(vehicle_panel):
			surface_block.interact()
	elif event.physical_keycode==KEY_B and screen=="gear":
		gear_page().toggle_bag()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_B and screen == "surface" and view.has_method("toggle_pack"):
		view.toggle_pack()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_SPACE and screen == "surface":
		use_active_item()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode in [KEY_1, KEY_KP_1] and screen == "surface":
		if not check_trip_timeout():
			var problem := ""
			if not is_instance_valid(surface_block) or surface_block.is_bright():
				state.flashlight_on = false
				problem = "当前光照充足，手电无需开启。"
			else:
				problem = state.toggle_flashlight()
				if story: story.notify_flashlight_attempt()
			SoundEvents.result("flashlight_toggle", problem.is_empty())
			refresh_surface_light()
			report(problem)
	elif event.physical_keycode in [KEY_2, KEY_KP_2] and screen == "surface":
		use_wrench()
	elif event.keycode == KEY_ESCAPE and is_instance_valid(vehicle_panel):
		close_vehicle()
	elif event.keycode == KEY_ESCAPE and not selection.is_empty():
		clear_selection()
	elif event.keycode == KEY_F and not selection.is_empty():
		flip_selection()
	elif event.keycode == KEY_R and not selection.is_empty():
		rotate_selection()
	elif event.keycode == KEY_ESCAPE and screen == "surface" and view.has_method("set_pack_open") and view.pack_open:
		view.set_pack_open(false)
	elif event.keycode == KEY_ESCAPE and screen == "rules":
		dismiss_rules()
	elif event.keycode == KEY_ESCAPE and is_instance_valid(active_overlay_ui):
		close_overlay_ui()
	elif event.keycode == KEY_ESCAPE and screen == "surface":
		# Let the open container or extraction dialog handle its own cancel first.
		if surface_block.inspecting_container or surface_block.interacting_npc:
			return
		show_settings()
	elif event.keycode == KEY_ESCAPE and screen not in ["cabin", "surface", "game_over"]:
		show_cabin()
	else:
		return
	get_viewport().set_input_as_handled()

func cabin_art() -> void:
	home_backdrop = view.get_node_or_null("HomeBackdrop")
	if home_backdrop == null:
		home_backdrop = BACKDROP.instantiate()
		view.add_child(home_backdrop)
	# Modal pages keep the whole cabin, including raised rails/furniture, below UI.
	home_backdrop.z_index=0 if screen=="cabin" else -10
	home_backdrop.interaction_enabled = screen == "cabin"
	home_backdrop.configure_world(self)
	if use_authored_cabin and state.carriage_count == 1:
		home_backdrop.hide()
		var cabin := CABIN_ARTWORK.instantiate()
		cabin.z_index = home_backdrop.z_index
		view.add_child(cabin)
		view.move_child(cabin, 0)
		if screen == "cabin":
			cabin.configure(self, _pending_cabin_message)
			_pending_cabin_message = ""
		else:
			cabin.mouse_filter = MOUSE_FILTER_IGNORE
			cabin.process_mode = Node.PROCESS_MODE_DISABLED
		cabin.restore_view(_saved_cabin_view)
	elif state.carriage_count > 1:
		home_backdrop.show_train_player(_saved_cabin_view)
	set_story_settings_hidden(story_settings_hidden)
	if screen == "cabin" and not (use_authored_cabin and state.carriage_count == 1) and view.get_node_or_null("CabinVignette") == null:
		var vignette := ColorRect.new()
		vignette.name = "CabinVignette"
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/ui/vignette.gdshader")
		vignette.material = material
		view.add_child(vignette)
		view.move_child(vignette, 1)

func page_scene(path: String) -> PackedScene:
	if not _loaded_pages.has(path):
		_loaded_pages[path] = load(path) as PackedScene
	return _loaded_pages[path]

func begin_page(kind: String, scene: PackedScene = null) -> void:
	close_overlay_ui()
	if is_instance_valid(view):
		if screen == "cabin":
			var old_cabin := view.get_node_or_null("CabinArtwork")
			if old_cabin != null:
				_saved_cabin_view = old_cabin.capture_view()
			elif is_instance_valid(home_backdrop) and home_backdrop.train_count > 1:
				_saved_cabin_view = home_backdrop.capture_view()
		var tr := get_node_or_null("/root/SceneTransition")
		if tr != null and screen != kind and not screen.is_empty():
			tr.capture_crossfade(0.22)
		view.hide()
		remove_child(view)
		view.queue_free()
	home_backdrop = null
	battery_slot_open = false
	battery_panel = null
	if kind != "surface":
		surface_block = null
		surface_pack = null
		vehicle_panel = null
	screen = kind
	SoundEvents.zone("amb_street" if kind == "surface" else "amb_cabin")
	selection = {}
	grids.clear()
	status = null
	time_label = null
	view = scene.instantiate() if scene != null else Control.new()
	if scene == null:
		view.name = kind.capitalize()
	view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(view)
	# Keep page visuals and GUI hit testing beneath the persistent settings button.
	move_child(view, $SettingsButton.get_index())
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func report(message: String, color: Color = AMBER) -> void:
	if is_instance_valid(status):
		status.text = message
		status.add_theme_color_override("font_color", color)

func energy_text(amount: float) -> String:
	var rounded := snappedf(amount, 0.1)
	return str(roundi(rounded)) if is_equal_approx(rounded, roundf(rounded)) else str(rounded)

func car_power_text() -> String:
	return "%s / %d 度" % [energy_text(state.car_power), State.CAR_CAPACITY]

func power(parent: Control, at: Vector2, title: String, value: String, tint: Color) -> void:
	plate(parent, Rect2(at, Vector2(232, 64)), Color("29292c"), BORDER)
	plate(parent, Rect2(at, Vector2(3, 64)), tint)
	label(parent, title, Rect2(at + Vector2(15, 0), Vector2(75, 64)), 15, MUTED)
	label(parent, value, Rect2(at + Vector2(84, 0), Vector2(133, 64)), 20, tint, HORIZONTAL_ALIGNMENT_RIGHT)

func show_cabin(message: String = "") -> void:
	if is_instance_valid(map_scene) and map_scene.active:
		map_scene.exit(message)
		return
	var authored_active := use_authored_cabin and state.carriage_count == 1
	_pending_cabin_message = message if authored_active else ""
	begin_page("cabin", preload("res://scenes/game/cabin_page.tscn"))
	cabin_art()
	if authored_active:
		view.get_node("BaseTitle").hide()
		view.get_node("StationStatus").hide()
		return
	view.get_node("BaseTitle").text = "终末地铁 · %s" % state.base_name
	view.get_node("StationStatus").text = "%s / %s / %s" % [state.station, state.date_text(), state.weather()]
	power(view, Vector2(641, 8), "车内电源", car_power_text(), MINT)
	power(view, Vector2(889, 8), "账户余额", "%s 度" % energy_text(state.account), AMBER)
	var has_charger := state.has_charger(state.station)
	action(view, "充电站" if has_charger else "找充电站", Rect2(32, 78, 122, 32),
		show_charger.bind("") if has_charger else find_charger)
	action(view, "电池充电", Rect2(164, 78, 122, 32), show_battery_charger.bind(""))
	action(view, "汽修培训" if state.station == AutoRepair.STATION else "技能", Rect2(296, 78, 122, 32), show_skills.bind(""))
	label(view, "%d 节车厢 · 行车 %d 度/站 · 每日 %s 度" % [state.carriage_count, state.travel_cost_per_stop(), energy_text(state.daily_power_cost())], Rect2(32, 116, 1100, 25), 15, MINT)
	if state.debt > 0:
		label(view, "欠费 %s 度" % energy_text(state.debt), Rect2(964, 82, 268, 32), 16, AMBER)
	if not message.is_empty():
		plate(view, Rect2(208, 647, 864, 38), Color("252527e8"), BORDER)
		label(view, message, Rect2(222, 647, 836, 38), 16, MINT, HORIZONTAL_ALIGNMENT_CENTER)

func show_skills(message: String = "") -> void:
	const SCENE_PATH := "res://scenes/ui/skills_page.tscn"
	if screen != "skills" or not is_instance_valid(view) or view.scene_file_path != SCENE_PATH:
		begin_page("skills", page_scene(SCENE_PATH))
		view.back_requested.connect(show_cabin.bind(""), CONNECT_DEFERRED)
		view.enroll_requested.connect(enroll_course)
	view.configure(self, message)

func enroll_course(level: int) -> void:
	var problem := state.enroll_auto_repair(level)
	SoundEvents.result("skill_enroll", problem.is_empty())
	var message := "已掌握汽修 %d 级。" % level
	if level == 1:
		message += " 带上扳手，靠近废车按 2 拆解。"
	show_skills(message if problem.is_empty() else problem)

func close_overlay_ui() -> void:
	if is_instance_valid(active_overlay_ui):
		var old_ov := active_overlay_ui
		match old_ov.name:
			&"BagOverlay": SoundEvents.play("bag_close")
			&"LockerOverlay": SoundEvents.play("locker_close")
			_: SoundEvents.play("ui_close")
		active_overlay_ui = null
		var tr := get_node_or_null("/root/SceneTransition")
		if tr != null:
			tr.fade_out_free(old_ov, 0.14)
		else:
			old_ov.queue_free()
	if screen == "cabin" and is_instance_valid(view):
		var cabin := view.get_node_or_null("CabinArtwork")
		if cabin != null and cabin.has_method("refresh_dynamic"):
			cabin.refresh_dynamic("")

func open_overlay_ui(node: Control) -> void:
	close_overlay_ui()
	active_overlay_ui = node
	add_child(node)
	match node.name:
		&"BagOverlay": SoundEvents.play("bag_open")
		&"LockerOverlay": SoundEvents.play("locker_open")
		&"GameOverOverlay": pass
		_: SoundEvents.play("ui_panel_open")
	if has_node("SettingsButton"):
		move_child(node, $SettingsButton.get_index())
	var tr := get_node_or_null("/root/SceneTransition")
	if tr != null:
		tr.fade_in_node(node, 0.18)
	var r3840 := node.get_node_or_null("ViewportContainer/Viewport/Root3840") as Control
	if r3840 != null:
		preload("res://scripts/ui/ui_motion.gd").pop_in(r3840, 26.0, 0.97, 0.24)

func _is_live_psd_cabin() -> bool:
	return use_authored_cabin and state.carriage_count == 1 and screen == "cabin" and is_instance_valid(view) and view.get_node_or_null("CabinArtwork") != null

func use_hotspot(kind: String) -> void:
	match kind:
		"locker": show_locker()
		"bag": show_bag()
		"trade":
			trade_supplies = false
			show_trade()
		"rest": show_rest()
		"preparation": show_gear()
		"gear":
			loadout = {"heavy": false, "inventory_tools":true}
			state.sync_carried_tools()
			show_gear()
		"news":
			show_news()

func show_bag() -> void:
	if _is_live_psd_cabin():
		var ov := preload("res://scripts/ui/bag_overlay.gd").new()
		ov.name = "BagOverlay"
		ov.configure(self)
		ov.closed.connect(close_overlay_ui)
		open_overlay_ui(ov)
		return
	show_locker()

func modal(title: String, bounds: Rect2, on_close: Callable = Callable()) -> Panel:
	cabin_art()
	overlay(view, Color("111113ae"))
	var frame := plate(view, bounds, DARK, BORDER)
	label(frame, title, Rect2(24, 13, bounds.size.x - 130, 44), 28)
	var close_x := bounds.size.x - (192.0 if screen == "gear" and bounds.size.x >= 1280.0 else 88.0)
	action(frame, "关闭", Rect2(close_x, 18, 64, 34), on_close if on_close.is_valid() else show_cabin.bind(""))
	plate(frame, Rect2(24, 66, bounds.size.x - 48, 1), BORDER)
	return frame

func show_rules(message: String) -> void:
	begin_page("rules")
	var panel := modal("简要规则", Rect2(302, 99, 676, 522), dismiss_rules)
	var rules := [
		["用电与欠费", "行车每站耗 %d 度，车厢每日耗 %d 度。充电、购物和防护服租金可挂账。" % [state.travel_cost_per_stop(), state.daily_power_cost()]],
		["限时探索", "每次出站限时 %d 秒。装备手电并装入七号电池，暗处按 1 照明。地库暂停计时，按 C 换防护服电芯。" % state.trip_limit()],
		["防护服与撤离", "普通服租金 %d 度，高级服租金 %d 度，另付押金 %d 度。押金须用余额支付，撤离退还。超时丢失背包，押金不退。" % [state.suit_rent(false), state.suit_rent(true), state.HEAVY_DEPOSIT]],
		["休息与存档", "点击床铺可睡到次日并保存。%s会结束本轮。" % state.DEBT_END_REASON],
	]
	for index in range(rules.size()):
		var y := 83 + index * 89
		label(panel, rules[index][0], Rect2(24, y, 628, 25), 18, MINT)
		wrapped(panel, rules[index][1], Rect2(24, y + 28, 628, 53), 16, TEXT)
	if not message.is_empty():
		label(panel, message, Rect2(24, 440, 628, 21), 14, AMBER)
	action(panel, "开始游戏", Rect2(24, 466, 628, 41), func():
		if state.day==1 and not story.enabled and not FileAccess.file_exists(save_path): story.start()
		dismiss_rules(), true)

func dismiss_rules() -> void:
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	var seen := FileAccess.open(save_path + ".rules_seen", FileAccess.WRITE)
	if seen != null:
		seen.store_string("seen\n")
		seen.close()
	show_cabin()

func show_charger(message: String = "") -> void:
	if _is_live_psd_cabin():
		var ov := preload("res://scripts/ui/charging_overlay.gd").new()
		ov.name = "ChargingOverlay"
		ov.configure(self, false, message)
		ov.closed.connect(close_overlay_ui)
		open_overlay_ui(ov)
		return
	begin_page("charger")
	var panel := modal("车辆充电 · %s" % state.station, Rect2(300, 148, 680, 424))
	var supply := state.charger_stock(state.station)
	var limit := state.car_charge_limit()
	var service := "本站今日剩余 %s 度" % energy_text(supply)
	if state.is_blackout():
		service = "今日停电，充电站暂停。"
	label(panel, service, Rect2(24, 85, 632, 33), 21, MINT if supply > 0 else AMBER)
	label(panel, "车内电源  %s" % car_power_text(), Rect2(24, 132, 302, 31), 19)
	label(panel, "账户余额  %s 度" % energy_text(state.account), Rect2(340, 132, 316, 31), 19, AMBER)
	label(panel, "充入多少就扣多少，账户不足的部分记为欠费。",
		Rect2(24, 180, 632, 25), 15, MUTED)
	vehicle_charge_option(panel, "充入", 30.0, limit, Rect2(24, 223, 170, 44))
	vehicle_charge_option(panel, "充入", 100.0, limit, Rect2(206, 223, 178, 44))
	vehicle_charge_option(panel, "充到上限", limit, limit, Rect2(396, 223, 260, 44), true)
	label(panel, "待还欠费  %s 度" % energy_text(state.debt), Rect2(24, 300, 410, 36), 17, AMBER)
	action(panel, "查其他充电站", Rect2(474, 300, 182, 36), find_charger)
	status = label(panel, "", Rect2(24, 359, 632, 32), 16, AMBER)
	report(message)

func vehicle_charge_option(parent: Control, title: String, amount: float, limit: float, bounds: Rect2, prominent: bool = false) -> void:
	var shortfall := state.credit_shortfall(amount)
	var caption := "%s %s 度" % [title, energy_text(amount)]
	var enabled := amount > 0.0 and amount <= limit
	if enabled and shortfall > 0.0:
		caption += " · 欠 %s 度" % energy_text(shortfall)
	var button := action(parent, caption, bounds, charge_vehicle.bind(amount), prominent)
	button.disabled = not enabled

func added_debt_note(previous_debt: float) -> String:
	var amount := state.debt - previous_debt
	return " · 新增欠费 %s 度" % energy_text(amount) if amount > 0.0 else ""

func charge_vehicle(requested: float) -> void:
	var previous_debt := state.debt
	var amount := state.charge_car(requested)
	SoundEvents.result("charge_car", amount > 0.0)
	var message := "已充入 %s 度%s" % [energy_text(amount), added_debt_note(previous_debt)]
	show_charger(message if amount > 0.0 else "当前无法向车辆充电。")

func show_battery_charger(message: String = "") -> void:
	if _is_live_psd_cabin():
		var ov := preload("res://scripts/ui/charging_overlay.gd").new()
		ov.name = "BatteryChargingOverlay"
		ov.configure(self, true, message)
		ov.closed.connect(close_overlay_ui)
		open_overlay_ui(ov)
		return
	begin_page("battery_charger")
	var panel := modal("电池充电 · 车内电源", Rect2(300, 126, 680, 478))
	label(panel, "半电池补满消耗 1 度，空电池消耗 2 度。", Rect2(24, 83, 620, 27), 17, MINT)
	charge_row(panel, "手电筒电池", State.NO_CELL, state.installed_charge, Rect2(24, 124, 609, 42))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	put(panel, scroll, Rect2(24, 181, 632, 187))
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	var index := 0
	for entry in state.inventory:
		if entry.kind != "aaa":
			continue
		index += 1
		var row := Control.new()
		row.custom_minimum_size.y = 47
		rows.add_child(row)
		charge_row(row, "备用电池 %d" % index, entry.id, entry.charge, Rect2(0, 0, 609, 42))
	if index == 0:
		label(panel, "背包里没有备用电池。", Rect2(24, 184, 632, 32), 15, MUTED)
	label(panel, "车内电源  %s" % car_power_text(), Rect2(24, 382, 632, 27), 17, AMBER)
	status = label(panel, "", Rect2(24, 424, 632, 31), 16, AMBER)
	report(message)

func charge_row(parent: Control, title: String, id: int, charge: int, bounds: Rect2) -> void:
	var text := "未装入" if charge == State.NO_CELL else "%d%%" % charge
	label(parent, "%s · %s" % [title, text], Rect2(bounds.position, Vector2(330, bounds.size.y)), 16)
	var cost := state.battery_fill_cost(charge)
	var caption := "充满 · %s 度" % energy_text(cost) if cost > 0.0 else "充电"
	var charge_button := action(parent, caption,
		Rect2(bounds.position + Vector2(bounds.size.x - 158, 0), Vector2(158, bounds.size.y)), charge_battery.bind(id))
	charge_button.disabled = cost <= 0.0 or state.car_power < cost

func charge_battery(id: int) -> void:
	var problem := state.recharge_battery(id)
	SoundEvents.result("charge_battery", problem.is_empty())
	show_battery_charger("电池已充满。" if problem.is_empty() else problem)

func find_charger() -> void:
	var routes := Rail.routes_from(state.station)
	var nearest := ""
	for location in routes:
		if location == state.station or not state.has_charger(location):
			continue
		if nearest.is_empty():
			nearest = location
		var travel_cost: int = (routes[location].size() - 1) * state.travel_cost_per_stop()
		if state.charger_stock(location) > 0.0 and state.car_power >= travel_cost:
			open_market_map(location)
			return
	if not nearest.is_empty():
		open_market_map(nearest)

func show_rest() -> void:
	if _is_live_psd_cabin():
		var ov := preload("res://scripts/ui/rest_overlay.gd").new()
		ov.name = "RestOverlay"
		ov.configure(self)
		ov.closed.connect(close_overlay_ui)
		ov.slept.connect(func():
			close_overlay_ui()
			sleep_and_save()
		)
		open_overlay_ui(ov)
		return
	begin_page("rest")
	var panel := modal("休息与存档", Rect2(340, 180, 600, 360))
	label(panel, "醒来日期   %s" % state.date_text(1), Rect2(24, 85, 480, 34), 20, MINT)
	var after := state.survival_after_day()
	label(panel, "待还欠费 %s 度     结算后连续欠费 %d / %d 天" % [energy_text(state.debt), after.days_in_debt, state.DEBT_DAY_LIMIT],
		Rect2(24, 145, 552, 32), 16, MUTED)
	label(panel, "车厢每日耗电 %d 度     结算后车内剩余 %s 度" % [state.daily_power_cost(), energy_text(state.overnight_power())],
		Rect2(24, 189, 552, 32), 16, MUTED)
	status = label(panel, "", Rect2(24, 259, 552, 26), 15, AMBER)
	report("今晚结算会结束本轮。" if not after.game_over_reason.is_empty() else "")
	action(panel, "睡到下一天并保存", Rect2(24, 290, 552, 43), sleep_and_save, true)

func sleep_and_save() -> void:
	var err := state.save_next_day(save_path)
	if err == OK:
		if state.game_over_reason.is_empty():
			SoundEvents.play("rest_sleep")
			var saved := "已保存 · %s" % state.date_text()
			if state.Recovery.next_message(state): saved += "　心如止水有新消息"
			show_cabin(saved)
		else:
			show_game_over()
	else:
		SoundEvents.play("ui_error")
		report("存档写入失败（%s）。" % error_string(err))

func show_game_over() -> void:
	SoundEvents.play("game_over")
	if use_authored_cabin and state.carriage_count == 1:
		var ov := preload("res://scripts/ui/gameover_overlay.gd").new()
		ov.name = "GameOverOverlay"
		ov.configure(self)
		ov.restart_requested.connect(restart_game)
		open_overlay_ui(ov)
		return
	begin_page("game_over")
	cabin_art()
	overlay(view, Color("111113c9"))
	var panel := plate(view, Rect2(340, 205, 600, 310), DARK, BORDER)
	label(panel, "游戏结束", Rect2(28, 23, 544, 52), 34)
	wrapped(panel, state.game_over_reason, Rect2(28, 91, 544, 81), 22, AMBER)
	status = label(panel, "", Rect2(28, 193, 544, 28), 15, AMBER)
	action(panel, "开始新游戏", Rect2(28, 241, 544, 43), restart_game, true)

func restart_game() -> void:
	var fresh := State.new()
	fresh.story = {"enabled": true}
	fresh.base_name = state.base_name
	var err := fresh.save_current(save_path)
	if err != OK:
		report("新存档写入失败（%s）。" % error_string(err))
		return
	state.quest_progress_changed.disconnect(_sync_quests)
	state = fresh
	_bind_quests()
	story.bind_state()
	focused_carriage = 0
	_saved_cabin_view.clear()
	show_cabin()

func show_trade(message: String = "") -> void:
	const SCENE_PATH := "res://scenes/commerce/trade.tscn"
	if screen != "trade" or not is_instance_valid(view) or view.scene_file_path != SCENE_PATH:
		begin_page("trade", page_scene(SCENE_PATH))
		view.configure(self)
	view.refresh(message)

func set_trade_supplies(enabled: bool) -> void:
	trade_supplies = enabled
	show_trade()

func buy_item(kind: String) -> void:
	var previous_debt := state.debt
	var problem := state.purchase(kind)
	SoundEvents.result("trade_complete", problem.is_empty())
	var message := "已购买 %s，放入背包%s" % [state.item_name(kind), added_debt_note(previous_debt)]
	show_trade(message if problem.is_empty() else problem)

func sell_item(id: int) -> void:
	var old_debt := state.debt
	var amount := state.sell(id)
	SoundEvents.result("trade_complete", amount > 0)
	var payment := snappedf(old_debt - state.debt, 0.1)
	if amount <= 0:
		show_trade("当前无法出售，请查看本站收购范围和额度。")
	elif payment > 0:
		show_trade("成交 %s 度 · 偿还欠费 %s 度" % [str(amount), str(payment)])
	else:
		show_trade("到账  +%s 度" % str(amount))

func open_market_map(location: String) -> void:
	ensure_map_scene()
	map_scene.enter(location)

func find_buyer(kind: String) -> void:
	var routes := Rail.routes_from(state.station)
	var destination := ""
	var best_distance := 0
	var best_price := 0.0
	for location in routes:
		var offer := state.market_offer("demand", kind, location)
		if offer.is_empty() or offer.remaining == 0:
			continue
		var distance: int = routes[location].size() - 1
		if destination.is_empty() or distance < best_distance or (distance == best_distance and offer.price > best_price):
			destination = location
			best_distance = distance
			best_price = offer.price
	if destination.is_empty():
		report("今天没有仍可收购 %s 的站点。" % state.item_name(kind))
	else:
		open_market_map(destination)

func ensure_map_scene() -> void:
	if not is_instance_valid(map_scene):
		map_scene = page_scene("res://scenes/map/metro_map.tscn").instantiate()
		map_scene.configure(self, _after_map)

func _after_map(message := "") -> void:
	if screen == "computer" and message.is_empty() and story.tutorial:
		story.early.back_map = true
		return
	show_cabin(message)

func show_news() -> void:
	ensure_map_scene()
	map_scene.enter("", true)
	if screen == "cabin" and map_scene.screen == "news" and story.active_id == "B10News":
		state.mark_story("news_read")

func show_computer() -> void:
	SoundEvents.play("terminal_boot")
	begin_page("computer", page_scene("res://scenes/ui/pasocol_desktop.tscn"))
	view.setup(state, story)
	view.chat_choice_requested.connect(story.select_chat_choice)
	view.open_map_requested.connect(show_map)
	view.install_requested.connect(func(): story.notify("install"))
	view.chat_contact_opened.connect(story.open_chat_contact)
	view.chat_advance_requested.connect(story.advance)
	view.chat_resend_requested.connect(story.chat_action_resend)
	view.chat_add_contact_requested.connect(story.chat_action_add_contact)
	view.chat_closed.connect(func():
		var meeting := state.has_story("appointment") and not state.has_story("meeting")
		var revisit := state.has_story("done/L02") and not state.has_story("done/L03")
		if state.station == "抚顺路" and (meeting or revisit):
			# Let the desktop SubViewport finish handling the closing click.
			show_cabin.call_deferred()
	)
	view.back_requested.connect(show_cabin)

func show_map() -> void:
	if not is_instance_valid(map_scene): SoundEvents.play("terminal_boot")
	ensure_map_scene()
	if map_scene.active: map_scene.show_map()
	else: map_scene.enter()

func add_grid(parent: Control, target: String, at: Vector2, pixels: int) -> void:
	var grid := CargoGrid.new()
	grid.setup(self, target, pixels)
	grid.position = at
	parent.add_child(grid)
	grids.append(grid)

func cargo_title(target: String) -> String:
	var dimensions := state.grid_size(target)
	return "%s   %d / %d 格" % ["柜子" if target == "locker" else "背包", state.used_cells(target), dimensions.x * dimensions.y]

func show_locker(message: String = "") -> void:
	if _is_live_psd_cabin():
		var ov := preload("res://scripts/ui/locker_overlay.gd").new()
		ov.name = "LockerOverlay"
		ov.configure(self)
		ov.closed.connect(close_overlay_ui)
		open_overlay_ui(ov)
		return
	begin_page("locker")
	if message.is_empty(): SoundEvents.play("locker_open")
	var panel := modal("柜子与背包", Rect2(130, 113, 1020, 495))
	preload("res://scripts/ui/metro_artwork.gd").add_to(panel)
	panel.add_theme_stylebox_override("panel", style(Color("28282cde"), Color("aaa5ad")))
	plate(panel, Rect2(26, 83, 428, 318), Color("37363ab8"), Color("928b98"))
	plate(panel, Rect2(502, 83, 478, 318), Color("37363ab8"), Color("928b98"))
	label(panel, cargo_title("bag"), Rect2(40, 91, 350, 34), 21)
	label(panel, cargo_title("locker"), Rect2(516, 91, 450, 34), 21)
	var bag_size := state.grid_size("bag")
	var bag_cell := maxi(1, mini(400 / maxi(1, bag_size.x), 260 / maxi(1, bag_size.y)))
	add_grid(panel, "bag", Vector2(40, 139), bag_cell)
	add_grid(panel, "locker", Vector2(516, 139), mini(52,mini(416/state.grid_size("locker").x,260/state.grid_size("locker").y)))
	action(panel,"一键放置所选",Rect2(40,48,180,32),quick_place_selected)
	action(panel,"整理背包",Rect2(230,48,140,32),sort_cargo.bind("bag"))
	action(panel,"整理柜子",Rect2(516,48,140,32),sort_cargo.bind("locker"))
	label(panel, "点选或拖动物品到目标格   /   滚轮或 R 旋转   /   F 镜像   /   右键取消", Rect2(40, 414, 930, 23), 16, MUTED)
	status = label(panel, "", Rect2(40, 447, 936, 27), 16, AMBER)
	report(message)

func click_cell(target: String, cell: Vector2i) -> void:
	if not selection.is_empty():
		move_cargo(target, cell)
		return
	var entry := state.entry_at(target, cell)
	if target == "pocket" and entry.get("kind") == "flashlight" and is_instance_valid(battery_panel):
		toggle_battery_slot()
		return
	if not entry.is_empty():
		select_cargo(target, entry.id)

func select_cargo(source: String, id: int) -> void:
	if check_trip_timeout():
		return
	if source == "ground" and is_instance_valid(surface_block) and not surface_block.can_take(id):
		report("走近物品后按 E 拾取。")
		return
	var entry := state.picked(source, id)
	if entry.is_empty():
		return
	selection = {"source": source, "id": id, "rotated": entry.rotated, "mirrored": entry.get("mirrored",false)}
	SoundEvents.play("item_pickup_ui")
	update_cargo_preview()

func clear_selection() -> void:
	selection = {}
	report("")
	for grid in grids:
		grid.queue_redraw()

func rotate_selection() -> void:
	selection.rotated = not selection.rotated
	SoundEvents.play("item_rotate")
	update_cargo_preview()

func flip_selection() -> void:
	selection.mirrored = not selection.get("mirrored",false)
	SoundEvents.play("item_rotate")
	update_cargo_preview()

func update_cargo_preview() -> void:
	var entry := state.picked(selection.source, selection.id)
	var shape := state.footprint(entry.kind, selection.rotated)
	report("已选 %s · %s · %d × %d" % [state.item_name(entry.kind), state.rarity_name(entry.kind), shape.x, shape.y], state.rarity_color(entry.kind))
	for grid in grids:
		grid.queue_redraw()

func drag_preview() -> Control:
	var entry := state.picked(selection.source, selection.id)
	var ghost := Panel.new()
	ghost.size = Vector2(152, 36)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := state.rarity_color(entry.kind)
	ghost.add_theme_stylebox_override("panel", style(Color("38383bee"), tint))
	label(ghost, state.item_name(entry.kind), Rect2(8, 0, 134, 36), 15, tint)
	return ghost

func move_cargo(target: String, cell: Vector2i) -> void:
	if check_trip_timeout() or selection.is_empty():
		return
	var entry := state.picked(selection.source, selection.id)
	if entry.is_empty():
		clear_selection()
		return
	if selection.source == "ground" and is_instance_valid(surface_block) and not surface_block.can_take(selection.id):
		clear_selection()
		report("走近物品后按 E 拾取。")
		return
	if not state.place(selection, target, cell):
		var problem := "该位置被占用或实际占位超出边界，请旋转或选择其他空位。"
		if target in ["active","backpack"]:problem=state.Equipment.plan(state,selection,target,cell).get("error",problem)
		elif selection.source=="backpack" and not state.inventory.is_empty():problem="请先清空背包内部物品，再卸下背包。"
		if target == "battery":
			problem = "从背包选择七号电池，再放入手电筒。"
		report(problem)
		SoundEvents.play("ui_error")
		return
	if check_trip_timeout():
		return
	var container_name: String = {"locker": "柜子", "preparation":"预备仓库", "bag": "背包", "battery": "手电筒","pocket":"装备栏","active":"主动位","backpack":"背包装备位"}.get(target,target)
	var message := "%s 已放入%s。" % [state.item_name(entry.kind), container_name]
	if target == "battery" or selection.source == "battery":
		SoundEvents.play("battery_swap")
	else:
		SoundEvents.play("pickup_world" if selection.source == "ground" else "item_place_ui")
	if screen == "locker":
		show_locker(message)
	elif screen == "gear":
		clear_selection()
		gear_page().refresh_inventory(message)
	else:
		show_surface(message)

func gear_page() -> Control:
	# The single-carriage page is mounted inside the view. The legacy view is the page itself.
	return view.get_node("PreparePage") if view.has_node("PreparePage") else view

func show_gear(message: String = "") -> void:
	if use_authored_cabin and state.carriage_count == 1:
		begin_page("gear")
		var prep := preload("res://scripts/ui/prepare_page.gd").new()
		prep.name = "PreparePage"
		view.add_child(prep)
		prep.configure(self, message)
		return
	begin_page("gear", page_scene("res://scenes/game/exploration_setup.tscn"))
	view.configure(self, message)

func installed_battery_text() -> String:
	return "未装七号电池" if state.installed_charge == State.NO_CELL else "%d%%" % state.installed_charge

func swap_button(parent: Control, bounds: Rect2) -> void:
	var button := action(parent, "更换电池 · 可用备用 %d" % state.usable_spares(), bounds, swap_battery)
	button.disabled = state.spare_battery().is_empty()

func swap_battery() -> void:
	if check_trip_timeout():
		return
	var problem := state.replace_battery()
	SoundEvents.result("battery_swap", problem.is_empty())
	var message := "已更换七号电池 · %s。" % installed_battery_text() if problem.is_empty() else problem
	if screen == "surface":
		show_surface(message)
	else:
		show_gear(message)

func choose_gear(key: String, enabled: bool) -> void:
	loadout[key] = enabled
	show_gear()

func has_authored_street(station: String) -> bool:
	if _street_district == null:
		_street_district = load(STREET_DISTRICT_PATH) as StreetDistrict
		_authored_station_scenes = _street_district.station_scenes()
	return _authored_station_scenes.has(station)

func confirm_departure() -> void:
	if not has_authored_street(state.station):
		report(NO_AUTHORED_STREET)
		SoundEvents.play("ui_error")
		return
	if story and story.departure_warning(): return
	depart_prepared()

func depart_prepared() -> void:
	if state.trip_active: return
	var previous_debt := state.debt
	var problem := state.depart(loadout, Rail.station_info(state.station).radiation, state.station)
	SoundEvents.result("depart_start", problem.is_empty())
	if not problem.is_empty():
		report(problem)
		return
	story.notify("depart")
	var debt_note := added_debt_note(previous_debt)
	begin_surface(page_scene(AUTHORED_EXPLORATION_PATH), "防护服已租用" + debt_note if not debt_note.is_empty() else "")

func begin_surface(scene: PackedScene, message: String) -> void:
	begin_page("surface", scene)
	view.configure(self)
	show_surface(message)

func show_surface(message: String = "") -> void:
	selection = {}
	update_trip_clock()
	update_surface_pack(true)
	refresh_surface_light()
	report(message)

func pick_up_surface_item(slot: int, inspected := false) -> void:
	if check_trip_timeout() or (is_instance_valid(surface_block) and not surface_block.can_take(slot)):
		return
	var kind := state.ground_kind(slot)
	if kind.is_empty():
		return
	if not inspected and kind == state.Recovery.DRUG and story and story.inspect_box(slot): return
	if not state.pick_up_ground(slot):
		SoundEvents.play("ui_error")
		report("随身储物格没有合适的空位。")
		return
	if inspected: state.mark_story("done/J06")
	var destination := "背包"
	if state.ItemCatalog.reserved(kind) and state.Recovery.locate(state, kind, true).get("container") == "pocket":
		destination = "口袋"
	show_surface("已拾取%s，放入%s。" % [state.item_name(kind), destination])
	SoundEvents.play("pickup_world")

func close_vehicle() -> void:
	if is_instance_valid(vehicle_panel):
		vehicle_panel.hide()
		vehicle_panel.queue_free()
		vehicle_panel = null
	if is_instance_valid(surface_block):
		surface_block.inspecting_vehicle = false

func show_vehicle(vehicle_id: String) -> void:
	if vehicle_id.is_empty() or check_trip_timeout() or surface_block.nearby_vehicle() != vehicle_id:
		return
	close_vehicle()
	clear_selection()
	surface_block.inspecting_vehicle = true
	SoundEvents.play("vehicle_open")
	var frame := Panel.new()
	frame.name = "VehicleParts"
	frame.add_theme_stylebox_override("panel", style(DARK, AMBER))
	put(view.interaction_panels, frame, Rect2(170, 278, 489, 298))
	vehicle_panel = frame
	label(frame, "废弃汽车", Rect2(19, 12, 230, 31), 22)
	var equipped: bool = state.has_wrench()
	var caption := "汽修 %d 级 · %s" % [state.auto_repair_level, "已携带扳手" if equipped else "未携带扳手，无法拆解"]
	label(frame, caption, Rect2(20, 43, 350, 23), 15, MINT if equipped else AMBER)
	var close_button := action(frame, "关闭", Rect2(406, 14, 64, 34), close_vehicle)
	close_button.name = "Close"
	var y := 72
	for course in AutoRepair.COURSES:
		for kind in course.parts:
			var required := AutoRepair.required_level(kind)
			var taken := state.vehicle_part_taken(vehicle_id, kind)
			var caption_right := "已拆除" if taken else "缺少扳手" if not equipped else "需汽修 %d 级" % required if state.auto_repair_level < required else "拆下并收纳"
			var dimensions := state.footprint(kind)
			plate(frame, Rect2(19, y, 451, 39), Color("2e283e"), BORDER)
			var remaining := state.vehicle_remaining(vehicle_id, kind)
			var total := state.vehicle_capacity(vehicle_id, kind)
			label(frame, "%s  %d/%d   %d×%d 格" % [state.item_name(kind), remaining, total, dimensions.x, dimensions.y], Rect2(29, y, 277, 39), 15, state.rarity_color(kind) if not taken else MUTED)
			var button := action(frame, caption_right, Rect2(315, y + 3, 148, 33), take_vehicle_part.bind(vehicle_id, kind))
			button.disabled = not equipped or taken or state.auto_repair_level < required
			y += 43

func take_vehicle_part(vehicle_id: String, kind: String) -> void:
	if check_trip_timeout() or surface_block.nearby_vehicle() != vehicle_id:
		return
	var problem := state.salvage_vehicle_part(vehicle_id, kind)
	SoundEvents.result("vehicle_salvage", problem.is_empty())
	if not problem.is_empty():
		report(problem)
		return
	show_surface()
	show_vehicle(vehicle_id)
	report("已拆下%s，放入背包。" % state.item_name(kind))

func update_surface_position() -> void:
	var cell: Vector2i = surface_block.cell()
	var title: String = surface_block.CELL_NAMES[cell.y][cell.x]
	var location: Dictionary = surface_block.active_building()
	if not location.is_empty():
		title = "%s · %d 楼" % [location.name, surface_block.floor_index + 1]
	if is_instance_valid(surface_location): surface_location.text = title
	var target: Dictionary = surface_block.interaction()
	var show_prompt: bool = not target.is_empty() and (target.get("kind") == "pickup" or not surface_block.has_visual_target(target))
	surface_prompt.text = target.get("prompt", "[ E ]  " + target.caption) if show_prompt else ""
	if not location.is_empty() and not state.flashlight_on and not surface_block.is_bright() and target.is_empty():
		surface_prompt.text = "[ 1 ]  打开手电筒"
	if selection.get("source") == "ground" and not surface_block.can_take(selection.id):
		clear_selection()

func extract_from_block(destination: String) -> void:
	if check_trip_timeout():
		return
	if not is_instance_valid(surface_block) or not surface_block.station_nodes.has(destination):
		return
	var station = surface_block.station_nodes[destination]
	destination = station.station_name
	var cost := state.extraction_cost(destination)
	var problem := state.extract_at(destination)
	SoundEvents.result("extract_confirm", problem.is_empty())
	if not problem.is_empty():
		report(problem)
		return
	story.notify("return")
	var message := "已返回 %s。" % destination
	if cost > 0:
		message = "已从%s站撤离 · 车厢接应耗电 %d 度" % [destination, cost]
	show_cabin(return_message(message))

func update_surface_pack(_walking: bool) -> void:
	if screen != "surface" or not is_instance_valid(view):
		return
	if state.backpack_item.is_empty() and view.pack_open:
		view.set_pack_open(false)
	if state.equipped_flashlight().is_empty(): close_battery_slot()
	view.refresh_bag()
	view.refresh_active()

func toggle_battery_slot() -> void:
	if not is_instance_valid(battery_panel) or state.equipped_flashlight().is_empty(): return
	if battery_slot_open:
		close_battery_slot()
		return
	battery_slot_open = true
	battery_panel.show()

func close_battery_slot() -> void:
	battery_slot_open = false
	if is_instance_valid(battery_panel): battery_panel.hide()
	if selection.get("source") == "battery": clear_selection()

func use_wrench() -> void:
	if check_trip_timeout() or not is_instance_valid(surface_block) or get_viewport().gui_is_dragging(): return
	if is_instance_valid(vehicle_panel):
		close_vehicle()
		return
	if surface_block.interacting_npc or surface_block.inspecting_container: return
	var problem := state.equip_wrench()
	if not problem.is_empty():
		report(problem)
		return
	clear_selection()
	update_surface_pack(false)
	var nearby: String = surface_block.nearby_vehicle()
	if nearby.is_empty():
		report("扳手已装备，靠近废车按 2 拆解。")
		return
	if view.pack_open: view.set_pack_open(false)
	show_vehicle(nearby)

func refresh_equipment() -> void:
	if screen == "surface" and is_instance_valid(view):
		var hud := view.get_node_or_null("PsdHudOverlay")
		if hud and hud.has_method("refresh_charge"): hud.refresh_charge()
	if not is_instance_valid(flashlight_button):
		return
	var caption := "手电筒 · %s · %s" % ["开" if state.flashlight_on else "关", installed_battery_text()]
	flashlight_button.disabled = state.gear.get("inventory_tools",false) and not state.carried_tools().light
	flashlight_button.text = "手电筒 · 未携带" if flashlight_button.disabled else caption
	flashlight_button.add_theme_color_override("font_color", MINT if state.flashlight_on else TEXT)
	if is_instance_valid(wrench_button) and is_instance_valid(surface_block):
		var equipped: bool = state.gear.wrench_equipped
		var caption_wrench := "未携带" if not state.gear.wrench else "已装备" if equipped else "已收起"
		wrench_button.text = "扳手 · " + caption_wrench
		wrench_button.add_theme_color_override("font_color", MINT if equipped else TEXT)
	for grid in grids:
		if grid.container == "battery":
			grid.queue_redraw()

func refresh_surface_light() -> void:
	refresh_equipment()
	if is_instance_valid(surface_block):
		surface_block.update_lighting()
		surface_block.queue_redraw()
		update_surface_position()

func return_message(message: String) -> String:
	if state.content_flags.has(state.Recovery.CHECK): return message
	return message if state.checkpoint_notice.is_empty() else message + "\n" + state.checkpoint_notice

func return_to_cabin() -> void:
	if check_trip_timeout():
		return
	if not state.extract_at(state.station).is_empty(): return
	SoundEvents.play("extract_confirm")
	story.notify("return")
	show_cabin(return_message("已返回 %s。" % state.station))

func update_trip_clock() -> void:
	if not is_instance_valid(time_label):return
	if is_instance_valid(view) and view.has_method("update_countdown"):view.update_countdown(state.remaining_ms(),state.trip_limit()*1000)
	if state.sheltered_ms >= 0:
		time_label.text = "地库 · 辐射暂停"
		time_label.add_theme_color_override("font_color", MINT)
		return
	var seconds := ceili(state.remaining_ms() / 1000.0)
	var caption := "探索 %02d:%02d" % [seconds/60,seconds%60]
	if time_label.text == caption:
		return
	time_label.text = caption
	if not view.has_method("update_countdown"):time_label.add_theme_color_override("font_color", Color("ff9188") if seconds <= 5 else AMBER)

func check_trip_timeout() -> bool:
	if not state.trip_active or state.remaining_ms() > 0:
		return false
	var lost_deposit := state.fail_trip()
	SoundEvents.play("trip_timeout")
	story.notify("timeout")
	var loss := "背包丢失，口袋物品保留" if story.enabled else "携带物品全部丢失"
	if lost_deposit > 0: loss += " · 押金 %d 度不退" % lost_deposit
	show_cabin(return_message("外出超时 · " + loss))
	return true

func return_to_menu() -> void:
	if has_node("ReturnConfirmation"): return
	var dialog := ConfirmationDialog.new()
	dialog.name = "ReturnConfirmation"
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	dialog.dialog_text = "返回主菜单？未在床铺保存的进度将丢失。"
	dialog.confirmed.connect(func():
		close_settings()
		SoundEvents.play("scene_transition")
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func set_story_settings_hidden(hidden: bool) -> void:
	story_settings_hidden = hidden
	var single_cabin := screen == "cabin" and use_authored_cabin and state.carriage_count == 1
	$SettingsButton.visible = not hidden and not single_cabin
	if not is_instance_valid(view):
		return
	var cabin := view.get_node_or_null("CabinArtwork")
	if cabin:
		cabin.set_settings_visible(not hidden)
	var hud := view.get_node_or_null("PsdHudOverlay")
	if hud:
		hud.set_pause_visible(not hidden)

func show_settings() -> void:
	if story_settings_hidden or is_instance_valid(settings_panel):
		return
	if is_instance_valid(home_backdrop):
		home_backdrop.dragging = false
	settings_panel = SETTINGS.instantiate()
	# Only resume a clock that this panel actually paused.
	settings_paused_clock = state.trip_active and state.sheltered_ms < 0 and state.story_clock_ms < 0
	if settings_paused_clock:
		state.story_pause(true)
	settings_was_paused = get_tree().paused
	settings_panel.closed.connect(close_settings)
	settings_panel.return_requested.connect(return_to_menu)
	add_child(settings_panel)
	get_tree().paused = true

func close_settings() -> void:
	if not is_instance_valid(settings_panel):
		return
	if settings_paused_clock:
		state.story_pause(false)
		settings_paused_clock = false
	get_tree().paused = settings_was_paused
	settings_panel.queue_free()
	settings_panel = null

func equip_selected_active(id: int = -1, source: String = "") -> void:
	if check_trip_timeout(): return
	if id < 0:
		if selection.get("source") not in ["bag","preparation"]: report("先在储物格中选中道具。"); return
		id = int(selection.id)
	if source.is_empty():source=selection.get("source","bag")
	var problem := state.equip_active(id,source)
	SoundEvents.result("item_place_ui", problem.is_empty())
	if problem.is_empty():
		clear_selection()
		if screen=="gear":gear_page().refresh_inventory("道具已装备，不再占用储物格。")
		else:
			update_surface_pack(true)
			report("道具已装备到主动位，不再占用背包格。")
	else: report(problem)

func unequip_active_item() -> void:
	if check_trip_timeout(): return
	var problem := state.unequip_active()
	SoundEvents.result("item_place_ui", problem.is_empty())
	if problem.is_empty():
		clear_selection();update_surface_pack(true);report("主动道具已放回背包。")
	else: report(problem)

func use_active_item() -> void:
	if check_trip_timeout(): return
	var problem := state.use_active()
	SoundEvents.result("active_item_use", problem.is_empty())
	if problem.is_empty():
		clear_selection();update_surface_pack(true);report("已使用主动道具。")
	else: report(problem)

func sort_cargo(container:String)->void:
	if check_trip_timeout():return
	var problem:=state.sort_container(container)
	SoundEvents.result("item_sort", problem.is_empty())
	clear_selection()
	if screen=="locker":show_locker(problem if not problem.is_empty() else "整理完成，物品数量与状态已保留。")
	elif screen=="gear":gear_page().refresh_inventory(problem if not problem.is_empty() else "整理完成。")
	elif screen=="surface":update_surface_pack(true);report(problem if not problem.is_empty() else "背包整理完成。")

func quick_place_selected()->void:
	if check_trip_timeout():return
	if selection.is_empty():report("先选中物品，再一键放置。也可 Shift+点击物品快速放置。");return
	var source:String=selection.source
	if source=="ground":pick_up_surface_item(int(selection.id));return
	if screen == "surface" and source == "bag":
		# A Shift-click must never send a cell or lamp into the hidden active slot.
		if state.picked(source,selection.id).get("kind") not in ["flashlight","aaa"]:
			equip_selected_active()
		return
	var target := "bag"
	if source == "bag":
		target = "preparation" if screen == "gear" and gear_page() == view else "locker"
	var problem:=state.auto_place(selection,target)
	SoundEvents.result("item_place_ui", problem.is_empty())
	if problem.is_empty():clear_selection()
	if screen=="locker":show_locker(problem if not problem.is_empty() else "物品已自动放置。")
	elif screen=="gear":gear_page().refresh_inventory(problem if not problem.is_empty() else "物品已自动放置。")
	elif screen=="surface":update_surface_pack(true);report(problem if not problem.is_empty() else "物品已自动放置。")

func quick_pickup_nearby()->void:
	if check_trip_timeout() or not is_instance_valid(surface_block):return
	var slots:Array=[]
	for slot in range(surface_block.LOOT.size()):
		if not surface_block.LOOT[slot].has("cabinet") and surface_block.can_take(slot):slots.append(slot)
	var count:=quick_pickup_slots(slots)
	report("已拾取%d件物资；未装下或不在范围内的物资仍在原处。" % count)

func quick_pickup_slots(slots:Array)->int:
	if check_trip_timeout() or not is_instance_valid(surface_block):return 0
	var count:=0
	for slot in slots:
		if surface_block.can_take(int(slot)) and state.pick_up_ground(int(slot)):count+=1
	if count>0:
		SoundEvents.play("pickup_world")
		clear_selection();update_surface_pack(true);surface_block.update_interaction_visuals()
	return count


func toggle_equipped_bag() -> void:
	if state.backpack_item.is_empty():report("请先装备背包物品。");return
	if screen=="gear":gear_page().toggle_bag()
	elif screen=="surface":view.toggle_pack()

func _exit_tree() -> void:
	SoundEvents.zone("")
