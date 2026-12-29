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


func _snap(name: String) -> void:
	var cap := OS.get_environment("METRO_CAPTURE_DIR")
	if cap.is_empty():
		return
	await create_timer(0.28).timeout
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(cap.path_join(name + ".png"))


func press_b() -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_B
		key.physical_keycode = KEY_B
		key.pressed = down
		root.push_input(key, true)
	await process_frame


func run() -> void:
	root.size = Vector2i(1280, 720)

	# 1. Start menu (start.psd)
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _snap("01_start")
	check(menu.has_node("ViewportContainer"), "start.psd renders inside 4K SubViewport")
	menu.queue_free()
	await process_frame

	# 2. Save select (load.psd)
	var saves = load("res://scenes/ui/save_select.tscn").instantiate()
	root.add_child(saves)
	await _snap("02_load")
	check(saves.has_node("ViewportContainer"), "load.psd renders inside 4K SubViewport")
	saves.queue_free()
	await process_frame

	# 3. Home carriage (updated carriage-only.psd + live animated CabinPlayer!)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	current_scene = home
	await process_frame
	home.show_cabin()
	await process_frame
	await process_frame

	var cabin = home.view.get_node("CabinArtwork")
	var r: Control = cabin.get_node("ViewportContainer/Viewport/Root3840")
	check(home.state.grid_size("locker") == Vector2i(12, 7), "locker upgraded to 12x7 = 84 cells")
	check(r.get_node("CarriageWorld/HitsLayer").get_node_or_null("Hit_shelf") == null, "shelf interaction removed")
	check(r.get_node("CarriageWorld/ArtLayers").get_node_or_null("TradeWindowFill") != null, "trade window split with MULTIPLY fill")
	check(r.get_node("CarriageWorld/LedLayer").get_node_or_null("GrilleOverlay") == null, "LED black grille lines removed")
	check(r.get_node("CarriageWorld/PlayerLayer/Player") != null, "live animated CabinPlayer merged")
	await _snap("03_carriage_x0")

	# Auto-pan + walk to locker (opens when camera near target)
	cabin.start_interact("locker", func(): home.use_hotspot("locker"))
	await create_timer(0.65).timeout
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "LockerOverlay", "locker click pans camera, walks player, and opens LockerOverlay")
	await _snap("04_locker_overlay")
	home.close_overlay_ui()
	await process_frame

	# Bag opens ONLY bag overlay
	home.use_hotspot("bag")
	await process_frame
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "BagOverlay", "bag opens ONLY BagOverlay over live carriage")
	await _snap("05_bag_overlay")
	home.close_overlay_ui()
	await process_frame

	# Charging overlay
	home.show_charger()
	await process_frame
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "ChargingOverlay", "charging opens ChargingOverlay over live carriage")
	await _snap("06_charging_overlay")
	home.close_overlay_ui()
	await process_frame

	# Rest overlay WITH dark dim mask preserved
	home.show_rest()
	await process_frame
	check(is_instance_valid(home.active_overlay_ui) and home.active_overlay_ui.name == "RestOverlay", "rest opens RestOverlay over live carriage")
	await _snap("07_rest_overlay")
	home.close_overlay_ui()
	await process_frame

	# Settings overlay
	home.show_settings()
	await _snap("08_settings_overlay")
	home.close_settings()
	await process_frame

	# Shop with draggable 12x7 locker & drag hint badge
	home.state.station = "四平路"
	home.show_trade()
	await process_frame
	var shop_r: Control = home.view.get_node("ViewportContainer/Viewport/Root3840")
	check(shop_r.get_node("Nameboxes").get_node_or_null("DragHintLabel") != null, "shop displays drag hint badge")
	var shop_clip: Control = shop_r.get_node("LockerClip")
	check(shop_clip.clip_contents, "shop locker viewport is clipped for panning")
	# Simulate left-drag pan on empty cell area of shop locker
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = Vector2(900, 300)
	shop_clip.gui_input.emit(down)
	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(900, 120)
	shop_clip.gui_input.emit(drag)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(900, 120)
	shop_clip.gui_input.emit(up)
	check(home.view._locker_scroll_y > 100.0, "shop locker empty-cell left-drag scrolls vertically (got %.1f)" % home.view._locker_scroll_y)
	await _snap("09_shop_draggable")

	# Prepare-re with draggable 6x7 locker & drag hint badge
	home.show_gear()
	await process_frame
	var prep: Control = home.view.get_node("PreparePage")
	check(prep != null, "prepare-re page loaded")
	var prep_grid: Control = prep.get_node("ViewportContainer/Viewport/Root3840/LockerGrid")
	var pdown := InputEventMouseButton.new()
	pdown.button_index = MOUSE_BUTTON_LEFT
	pdown.pressed = true
	pdown.position = Vector2(800, 800)
	prep_grid._gui_input(pdown)
	var pdrag := InputEventMouseMotion.new()
	pdrag.position = Vector2(800, 560)
	prep_grid._gui_input(pdrag)
	var pup := InputEventMouseButton.new()
	pup.button_index = MOUSE_BUTTON_LEFT
	pup.pressed = false
	pup.position = Vector2(800, 560)
	prep_grid._gui_input(pup)
	check(prep_grid.get_scroll_offset().y > 100.0, "prepare locker empty-cell left-drag scrolls vertically (got %.1f)" % prep_grid.get_scroll_offset().y)
	# Reset scroll back to 0 for clean visual capture
	prep_grid.set_scroll_offset(Vector2.ZERO)
	await _snap("10_prepare_re")

	# Live exploration HUD (real_scene_hud_fin.psd) + station confirm overlay (real_scene_confirm.psd)
	home.state.station = "四平路"
	home.loadout["inventory_tools"] = true
	home.confirm_departure()
	await process_frame
	await process_frame
	check(home.screen == "surface", "confirm_departure enters surface (got %s, status=%s)" % [home.screen, home.status.text if home.status != null else ""])
	check(home.view.get_node_or_null("PsdHudOverlay") != null, "exploration mounts real_scene_hud_fin PsdHudOverlay")
	check(not home.view.get_node("LoadoutBar").visible, "legacy bottom-right LoadoutBar hidden on PSD exploration HUD")
	var hero: Node = home.view.get_node_or_null("StreetFrame/SurfaceBlock/AuthoredRooms/Explorer")
	check(hero != null and hero.get_script() == load("res://scripts/exploration/exploration_player.gd"), "animated exploration_player merged into street exploration")
	await _snap("13_exploration_hud")
	var time_lbl := home.view.get_node("PsdHudOverlay/ViewportContainer/Viewport/Root3840/TimeLbl") as Label
	check(time_lbl != null and time_lbl.text.begins_with("剩余时间：01:"), "exploration countdown preserves 1m30s (got %s)" % (time_lbl.text if time_lbl != null else "null"))
	var hud = home.view.get_node("PsdHudOverlay")
	var bag: Control = home.surface_pack
	check(not home.view.has_node("PackAnchor") and not bag.is_visible_in_tree(), "single backpack starts collapsed")
	var badge = hud.root3840.get_node("BagHint")
	check(badge.is_visible_in_tree() and badge.get_node("Text").text == "背包【B】", "red bag shortcut while collapsed")
	await press_b()
	var to_screen: Transform2D = hud.vp_container.get_global_transform()
	var pack: Rect2 = to_screen * bag.get_global_rect()
	var grid = bag.get_node("BagGrid")
	var row = bag.get_node("Equipment/WeaponsGrid")
	var strip: Rect2 = to_screen * row.get_global_rect()
	# Six usable slots plus the dedicated suit cell and gutters.
	var pocket_end: float = row.cell_origin(Vector2i(5,0)).x + row.cell_size
	check(not badge.visible and row.is_visible_in_tree() and strip.position.y > pack.end.y
		and home.view.get_global_rect().encloses(strip) and row.size.y == row.cell_size
		and row.size.x >= pocket_end and row.size.x - pocket_end < 8, "equipment row fits below the expanded bag")
	check(home.view.pack_open and home.surface_block.inspecting_pack and bag.is_visible_in_tree()
		and pack.end.x <= 310 and pack.position.y > 360 and home.view.get_global_rect().encloses(pack),
		"B opens the bottom-left backpack on screen")
	check(grid.size == Vector2(home.state.grid_size("bag") * grid.cell_size) and bag.get_global_rect().encloses(grid.get_global_rect()),
		"all equipped backpack cells fit in the HUD")
	var motion := InputEventMouseMotion.new()
	motion.position = to_screen * (grid.get_global_rect().end - Vector2(12, 12))
	motion.global_position = motion.position
	root.push_input(motion, true)
	check(hud.vp.gui_get_hovered_control() == grid, "last backpack cell receives pointer input through the HUD")
	await _snap("14_exploration_bag")
	await press_b()
	check(not home.view.pack_open and not bag.visible and badge.visible and not home.surface_block.inspecting_pack, "B closes the bag and restores movement")
	if home.view.has_method("confirm_station"):
		home.view.confirm_station("四平路", "确认从四平路返回车厢吗？", null)
		await process_frame
		check(home.view.get_node_or_null("ConfirmExtractOverlay") != null, "confirm_station opens ConfirmExtractOverlay")
		await _snap("11_confirm_extract")
		var conf_ov: Control = home.view.get_node_or_null("ConfirmExtractOverlay")
		if conf_ov != null:
			conf_ov.canceled.emit()
		await process_frame

	# Game over overlay
	home.state.game_over_reason = "测试角色 连续两天没喝水"
	home.show_game_over()
	await _snap("12_gameover")

	home.queue_free()
	await process_frame
	print("METRO_1220: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("METRO_1220_OK")
	quit(1 if failures else 0)
