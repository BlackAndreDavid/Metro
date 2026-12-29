extends SceneTree

var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func _click_vp(node: Control) -> void:
	await process_frame
	var at := node.get_global_rect().get_center() / 3.0
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		root.push_input(ev)
	await process_frame


func run() -> void:
	var capture_dir := OS.get_environment("METRO_CAPTURE_DIR")
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	current_scene = home
	await process_frame
	home.show_cabin()
	await process_frame
	await process_frame

	var cabin = home.view.get_node_or_null("CabinArtwork")
	check(cabin != null, "authored PSD cabin loaded")
	check(not home.get_node("SettingsButton").visible, "legacy top-right settings button hidden on PSD cabin")
	check(home.view.get_node_or_null("BuildModeButton") == null, "construction/build button removed")
	check(not home.view.get_node("BaseTitle").visible, "legacy BaseTitle hidden")

	var r: Control = cabin.get_node("ViewportContainer/Viewport/Root3840")
	check("四平路" in r.get_node("CarriageWorld/LedLayer/CenterClip/CenterLabel").text, "center LED shows the new starting station")
	check("100/500" in r.get_node("CarriageWorld/LedLayer/RightClip/PowerLabel").text, "right LED shows power and balance")
	check(r.get_node("CarriageWorld/ForegroundLayer").get_index() > r.get_node("CarriageWorld/LedLayer").get_index()
		and r.has_node("CarriageWorld/ForegroundLayer/FrontOverlay"), "foreground bulbs render in front of the scrolling LED text")
	check(r.get_node("CarriageWorld/DeskSupplies").get_child_count() == 0, "desk supplies stay empty")
	check(not r.has_node("CarriageWorld/HitsLayer/Hit_desk"), "no invisible desk button")

	# Hover wall screen -> 技能 label appears
	cabin._on_hotspot_hover("wall_screen", true)
	await process_frame
	var skill_lbl: Label = r.get_node("CarriageWorld/HoverLabelsLayer/HoverLabel_wall_screen")
	check(skill_lbl.visible and skill_lbl.text == "技能", "hovering wall_screen shows 技能 label")
	cabin._on_hotspot_hover("wall_screen", false)

	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("carriage_default_x0.png"))

	check(r.has_node("CarriageWorld/HitsLayer/Hit_laptop"), "computer remains interactive")

	home.show_rest()
	await process_frame
	var rest: Control = home.active_overlay_ui.root3840
	check(not rest.has_node("WaterL") and not rest.has_node("FoodL") and not rest.has_node("WarnBadge"), "no meal indicators or reminders at bedtime")
	check(rest.has_node("PowerInfo") and rest.has_node("DebtR"), "power and debt settlement remain visible")
	check(rest.get_node("DebtR").text.contains("0/3"), "rest preview shows the three-day debt limit")
	if not capture_dir.is_empty():
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("rest-clean.png"))
	var closing_rest: Node = home.active_overlay_ui
	home.close_overlay_ui()
	await closing_rest.tree_exited
	await process_frame
	var isolated := preload("res://scripts/cabin_state.gd").new()
	for kind in ["water", "ration", "item_1"]:
		isolated.active_item = {"kind": kind}
		check(not isolated.use_active().is_empty() and not isolated.active_item.is_empty(), "personal use does not consume " + kind)
	isolated.active_item = {}
	var supplies := isolated.inventory.duplicate(true)
	isolated.consume_supply("water")
	isolated.consume_supply("ration")
	check(isolated.inventory == supplies and not isolated.drank_today and not isolated.ate_today, "old consumption calls are harmless")
	var save_path := "user://test_meal_free_%d.save" % Time.get_ticks_usec()
	for n in 4:
		check(isolated.save_next_day(save_path) == OK and isolated.game_over_reason.is_empty(), "day %d does not need water or food" % (n + 1))
	var reopened := preload("res://scripts/cabin_state.gd").new()
	check(reopened.load_cabin(save_path, isolated.Rail.STATIONS.keys()) and reopened.day == isolated.day and reopened.inventory == isolated.inventory, "four-day save reloads with the same items")
	var old_slot := reopened.save_data()
	old_slot.merge({"days_without_water": 2, "days_without_food": 3, "game_over_reason": "连续两天未喝水、连续三天未进食"}, true)
	check(reopened.write_save(save_path, old_slot) == OK and isolated.load_cabin(save_path, isolated.Rail.STATIONS.keys()), "loads v20 hunger and thirst save")
	check(isolated.game_over_reason.is_empty() and isolated.days_without_water == 0 and isolated.days_without_food == 0, "loading an old slot clears hunger and thirst penalties")
	isolated.debt = 3.0
	for night in [1, 2]:
		check(isolated.save_next_day(save_path) == OK and isolated.days_in_debt == night
			and isolated.game_over_reason.is_empty(), "unpaid night %d still allows play" % night)
	check(reopened.load_cabin(save_path, isolated.Rail.STATIONS.keys()) and reopened.days_in_debt == 2
		and reopened.debt == 3.0 and reopened.game_over_reason.is_empty(), "reload before the final unpaid night")
	reopened.debt = 0.0
	check(reopened.save_next_day(save_path) == OK and reopened.days_in_debt == 0
		and reopened.game_over_reason.is_empty(), "full repayment resets the streak")
	reopened.debt = 1.0
	check(reopened.survival_after_day().days_in_debt == 1, "a new debt starts at one")
	isolated.debt = 0.1
	check(isolated.save_next_day(save_path) == OK and isolated.days_in_debt == 3
		and isolated.game_over_reason == "连续三天欠费未结清", "any unpaid balance on night three ends the run")
	check(reopened.load_cabin(save_path, isolated.Rail.STATIONS.keys()) and reopened.days_in_debt == 3
		and reopened.game_over_reason == isolated.game_over_reason, "third-night game over survives reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	isolated.restore_vitals({"game_over_reason": "连续两天未喝水、连续两天欠费未结清"})
	check(isolated.game_over_reason == "连续两天欠费未结清", "preserve the historical reason on an already ended save")

	# Pan right to expose charging, locker, bed
	cabin.camera_x = cabin.max_scroll_x
	cabin.target_x = cabin.max_scroll_x
	cabin._apply_camera()
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		root.get_texture().get_image().save_png(capture_dir.path_join("carriage_right_end.png"))

	# Bag opens ONLY BagOverlay over live carriage (camera pans automatically)
	cabin.camera_x = 0.0
	cabin.target_x = 0.0
	cabin._apply_camera()
	await process_frame
	await _click_vp(r.get_node("CarriageWorld/HitsLayer/Hit_bag"))
	await create_timer(0.65).timeout
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "BagOverlay", "clicking bag opens ONLY BagOverlay")
	home.close_overlay_ui()
	await process_frame

	# Return to cabin and test charging route (charger station vs non-charger station)
	home.state.station = "四平路"  # has charger
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	cabin._on_charging_clicked()
	await process_frame
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "ChargingOverlay", "charging opens ChargingOverlay when station has charger")
	home.close_overlay_ui()

	home.state.station = "同济大学"  # no charger
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	cabin._on_charging_clicked()
	await process_frame
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "BatteryChargingOverlay", "charging opens BatteryChargingOverlay when station has no charger")
	home.close_overlay_ui()

	# Return to cabin and click wall_screen -> skills_page
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	r = cabin.get_node("ViewportContainer/Viewport/Root3840")
	await _click_vp(r.get_node("CarriageWorld/HitsLayer/Hit_wall_screen"))
	await create_timer(0.65).timeout
	check(home.screen == "skills", "clicking wall_screen opens skills page")

	# Return to cabin and click trade_window -> shop trade
	home.show_cabin()
	await process_frame
	cabin = home.view.get_node("CabinArtwork")
	r = cabin.get_node("ViewportContainer/Viewport/Root3840")
	cabin.camera_x = cabin.max_scroll_x
	cabin.target_x = cabin.max_scroll_x
	cabin._apply_camera()
	await process_frame
	await _click_vp(r.get_node("CarriageWorld/HitsLayer/Hit_trade_window"))
	await create_timer(0.65).timeout
	check(home.screen == "trade", "clicking trade_window opens shop trade page")

	home.queue_free()
	await process_frame
	print("CARRIAGE_UI: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("CARRIAGE_UI_OK")
	quit(1 if failures else 0)
