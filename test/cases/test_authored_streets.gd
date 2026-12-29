extends SceneTree

const Native = preload("res://scripts/exploration/authored_surface.gd")
const Street = preload("res://scripts/exploration/street_map.gd")
const Rail = preload("res://scripts/cabin_map.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func press_e() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		root.push_input(event)

func run() -> void:
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	await process_frame
	var cabin = home.view.get_node_or_null("CabinArtwork")
	check(home.screen == "cabin" and cabin != null and cabin.is_visible_in_tree() and not home.home_backdrop.visible,
		"opening a single-carriage save shows the PSD cabin by default")
	if cabin == null:
		quit(1)
		return
	var door: Button = cabin.get_node("ViewportContainer/Viewport/Root3840/CarriageWorld/HitsLayer/Hit_main_door")
	var before := door.get_global_rect().position
	cabin.pan_by(1500)
	cabin._process(1.0)
	check(cabin.target_x == cabin.max_scroll_x and door.get_global_rect().position.x < before.x,
		"authored cabin can pan to the right edge, with interaction rect attached")
	var neutral := door.get_global_rect().position
	cabin.pan_by(-1500)
	cabin._process(1.0)
	check(cabin.target_x == 0 and door.get_global_rect().position.x > neutral.x,
		"authored cabin can reach the left edge")
	home.state.installed_charge = 100
	home.state.station = "四平路"
	home.state.car_power = 300
	home.state.inventory.clear()
	home.state.account = 2000.0
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = door.get_global_rect().get_center() / 3.0
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)
	cabin._process(0.25)
	await process_frame
	check(home.screen == "gear" and home.view.has_node("PreparePage"), "the PSD door opens the preparation page")
	var confirm: Button = home.view.get_node("PreparePage/ViewportContainer/Viewport/Root3840/StartBtn")
	check(not confirm.disabled and not home.view.has_node("ConfirmDeparture"), "authored station offers only the normal departure button")
	# This route walks from Siping into both high-radiation streets.
	home.gear_page().root3840.get_node("SuitHeavyBtn").pressed.emit()
	confirm.pressed.emit()
	await process_frame
	var native := home.surface_block as Native
	check(native != null, "normal departure flow can enter the new street district")
	if native == null:
		quit(1)
		return
	native.set_process(false)
	var street_one := native.current_street
	var cell_name: Label = home.view.get_node("CellName")
	check(cell_name.visible and cell_name.text == street_one.display_name
		and cell_name.get_node("HideTimer").wait_time == 1.8, "departure briefly shows the current cell name")
	var id_one := street_one.identity()
	var original_links := ["walk_sp_tj", "walk_sp_fs", "walk_tj_gq", "walk_tj_jp", "walk_gq_wj", "walk_wj_jw", "walk_gq_fd", "walk_fd_jw", "walk_fs_jp"]
	var hospital_links := ["xh_gate", "xh_peds", "xh_west", "xh_corridor", "xh_east"]
	check(native.street_stations.size() == 8 and native.passages.has_all(original_links) and native.warnings.is_empty(), "eight station streets and nine original paired paths")
	check(native.rooms.size() == 12 and native.passages.size() == 14 and native.passages.has_all(hospital_links), "four side streets and five hospital pairs")
	check(street_one.display_name == "四平路站" and street_one.get_node("Middle/地铁站/Art").texture.resource_path.ends_with("/exit_slat.svg"),
		"start at the Siping Road station entrance")
	check(native.camera_x == native.camera_bound(native.player_x), "first camera snaps to authored arrival")
	var station_arrival := street_one.get_node("Middle/地铁站/Arrival") as Marker2D
	var arrival_position := street_one.to_local(station_arrival.global_position)
	check(native.world_hero.position.is_equal_approx(arrival_position),
		"normal station departure uses both coordinates of the edited marker")
	var street_floor := street_one.floor_y
	var test_walk_y := street_floor + 43.0
	native.departure_walk_y = test_walk_y
	native.place_player(1600.0)
	native.move_horizontal(0.0, 0.5)
	native.refresh_scene()
	check(is_equal_approx(native.world_hero.position.y, test_walk_y) and is_equal_approx(street_one.floor_y, street_floor),
		"standing at an off-floor station arrival leaves the authored floor intact")
	var walk_speed := native.world_hero.walk_speed
	native.move_horizontal(1.0, 120.0 / walk_speed)
	native.refresh_scene()
	check(native.player_x > 1700.0 and is_equal_approx(native.world_hero.position.y, test_walk_y),
		"walking right across the street keeps the edited station height")
	native.move_horizontal(-1.0, 110.0 / walk_speed)
	native.refresh_scene()
	check(native.player_x < 1620.0 and is_equal_approx(native.world_hero.position.y, test_walk_y),
		"walking back left also keeps the edited station height")
	native.departure_walk_y = arrival_position.y
	var screen_center_x := native.get_global_rect().get_center().x
	native.place_player(1600.0)
	var start_x := native.player_x
	native.move_horizontal(1.0, 0.1)
	native.refresh_scene()
	check(native.player_x > start_x and is_equal_approx(native.world_hero.global_position.x, screen_center_x),
		"rightward movement keeps the player horizontally centered")
	var right_x := native.player_x
	native.move_horizontal(-1.0, 0.1)
	native.refresh_scene()
	check(native.player_x < right_x and is_equal_approx(native.world_hero.global_position.x, screen_center_x),
		"turning left keeps the player on the same centerline")
	native.place_player(street_one.walk_range.x)
	native.refresh_scene()
	check(is_equal_approx(native.camera_x, street_one.camera_limits.x + street_one.view_width / 2.0) and native.player_x < native.camera_x,
		"centered following still honors the authored left camera limit")
	var road_item = street_one.get_node("Middle/树下铜线")
	var style := preload("res://resources/pickup_marker.tres")
	var art: Sprite2D = road_item.get_node("Art")
	var bounds: Rect2 = road_item.area_bounds(street_one, "Interaction/Shape")
	var icon := style.texture
	var initial_size := style.size_px
	check(art.texture == icon and icon != home.state.ITEM_DEFINITIONS[road_item.item_kind].texture, "loose loot uses the shared glint, not the inventory texture")
	style.size_px = 64.0
	var wide := GradientTexture2D.new()
	wide.width = 96
	wide.height = 48
	style.texture = wide
	check(art.texture == wide and (art.texture.get_size() * art.scale).is_equal_approx(Vector2(64, 32)), "the marker can be replaced and sized without stretching")
	check(road_item.area_bounds(street_one, "Interaction/Shape") == bounds, "art size does not change pickup range")
	style.texture = icon
	style.size_px = initial_size
	var period := style.pulse_seconds
	style.pulse_seconds = 0.0
	check(is_equal_approx(style.opacity(), 1.0), "zero pulse gives a steady marker")
	style.pulse_seconds = period
	var capture_dir := OS.get_environment("METRO_CAPTURE_DIR")
	if not capture_dir.is_empty():
		native.player_x = road_item.position.x + 230.0
		native.refresh_scene()
		native.moved.emit()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("street-glint.png"))
	var reach: Rect2 = road_item.area_bounds(street_one, "Interaction/Shape")
	native.player_x = reach.end.x + 10.0
	native.refresh_scene()
	check(native.in_reach(road_item) and road_item.outline == null and art.is_visible_in_tree(),
		"ground loot is in reach and its glint shows without a separate outline")
	native.player_x = reach.end.x + 100.0
	native.refresh_scene()
	check(not native.in_reach(road_item), "leaving the trigger makes ground loot unreachable")
	native.player_x = road_item.position.x
	check(native.interaction().get("caption", "") == "拾取 " + home.state.item_name(road_item.item_kind), "nearby pickup caption uses the live item name")
	native.refresh_scene()
	native.moved.emit()
	check(home.surface_prompt.text.ends_with(native.interaction().caption), "nearby prompt reaches the HUD")
	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("street-prompt.png"))
	var slot: int = native.loot_slots[road_item]
	press_e()
	check(home.state.ground_kind(slot).is_empty() and not road_item.visible and home.state.inventory.size() == 1,
		"pickup uses active game's bag and stays collected")
	native.player_x = 285.0
	native.move_horizontal(-1.0, 1.0, true)
	var barrier = street_one.get_node("Middle/西侧路障")
	var wall: Rect2 = barrier.area_bounds(street_one, "Body/Shape")
	check(native.player_x >= wall.end.x and native.player_x < 180 and native.interaction().is_empty(),
		"the west barricade stops a sprint with no passage or interaction")
	press_e()
	check(native.current_street == street_one and not street_one.has_node("Middle/前往四川北路"), "west road is closed")
	var south = street_one.get_node("Middle/前往抚顺路")
	check(south.link_art_direction == Vector2i.DOWN and south.get_node("Art").texture == south.BACK_ARROW,
		"the southern exit points down towards Fushun Road")
	native.player_x = south.position.x
	native.move_horizontal(1.0, 0.03)
	check(native.current_street == street_one, "walking into an exit leaves the room until E")
	var deadline: int = home.state.trip_deadline_ms
	press_e()
	var fushun := native.current_street
	check(fushun.display_name == "抚顺路站" and home.state.trip_deadline_ms == deadline and home.state.inventory.size() == 1,
		"E changes street without resetting the expedition or bag")
	check(cell_name.visible and cell_name.text == fushun.display_name, "changing cells refreshes the name banner")
	check(not native.minimap_window().cells[Vector2i.ZERO].has("name"), "minimap cells carry no name labels")
	var right = fushun.get_node("Middle/前往江浦路")
	var jiangpu: Street = native.destination(right)[0]
	var left = jiangpu.get_node("Middle/前往抚顺路")
	check(is_equal_approx(right.get_node("Art").rotation, PI / 2.0) and is_equal_approx(left.get_node("Art").rotation, -PI / 2.0),
		"the two streets face each other horizontally")
	check(native.minimap_window().cells.has(Vector2i.UP) and native.minimap_window().cells.has(Vector2i.RIGHT)
		and fushun.get_node("Middle/前往四平路/Art").texture == south.FRONT_ARROW,
		"Fushun connects north to Siping and east to Jiangpu")
	native.player_x = right.position.x + 45.0
	native.refresh_scene()
	native.moved.emit()
	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("street-front-arrow.png"))
	press_e()
	check(native.current_street == jiangpu and cell_name.text == jiangpu.display_name,
		"using the right arrow enters Jiangpu Road")
	await create_timer(1.85).timeout
	check(not cell_name.visible, "cell name hides by itself after the short display time")
	native.player_x = left.position.x
	press_e()
	check(native.current_street == fushun and cell_name.visible, "left arrow returns and shows the street banner")
	native.player_x = fushun.get_node("Middle/前往四平路").position.x
	var original_name := street_one.display_name
	street_one.display_name = "已重命名主街"
	press_e()
	check(native.current_street == street_one and native.current_street.identity() == id_one and not road_item.visible
		and is_equal_approx(native.world_hero.position.y, arrival_position.y),
		"returning through the paired exit restores the outdoor height and preserves street identity and collected loot")
	street_one.display_name = original_name
	if not capture_dir.is_empty():
		await cell_name.get_node("HideTimer").timeout
	native.player_x = 3760.0
	native.move_horizontal(1.0, 0.8, true)
	check(native.player_x < 3867.0 and native.player_x > 3760.0, "sprinting cannot cross the obstacle collision")
	var building = street_one.get_node("Middle/建筑1")
	var exterior_art: Sprite2D = building.get_node("Exterior/门")
	var interior_art: Sprite2D = building.get_node("Interior/内侧")
	var exterior_color := exterior_art.self_modulate
	var interior_color := interior_art.self_modulate
	native.player_x = building.position.x
	native.camera_x = native.camera_bound(native.player_x)
	native.refresh_scene()
	native.moved.emit()
	var outline: Control = building.outline
	check(outline != null and outline.hovered and outline.get_parent() == exterior_art
		and outline.z_index == 0 and outline.z_as_relative, "outline traces only the original building entrance art")
	var outline_material: ShaderMaterial = outline.visual.material
	check(is_equal_approx(float(outline_material.get_shader_parameter("outline_width")), 4.0)
		and outline.visual.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR
		and outline.padded_image.get_width() == exterior_art.texture.get_width() + 12,
		"door outline leaves sampling room for its 4-texel width and 1-texel wave")
	check(is_equal_approx(float(outline_material.get_shader_parameter("outline_wave_amplitude")), 1.0)
		and outline_material.get_shader_parameter("outline_staggered_waves") and outline.show_behind_parent,
		"the door uses two staggered waves behind the original art")
	var art_origin := exterior_art.global_position
	var outline_origin := outline.global_position
	var door_bounds: Rect2 = building.area_bounds(street_one, "Interaction/Shape")
	await create_timer(0.55).timeout
	native.refresh_scene()
	check(outline.global_position.is_equal_approx(outline_origin) and exterior_art.global_position.is_equal_approx(art_origin)
		and building.area_bounds(street_one, "Interaction/Shape") == door_bounds,
		"the outline, door and interaction shape remain anchored across wave intervals")
	if not capture_dir.is_empty():
		building.set_interaction_highlighted(false)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("building-entrance-unoutlined.png"))
		native.refresh_scene()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("building-entrance.png"))
	press_e()
	var outer: Node2D = building.get_node("Exterior")
	check(native.inside == building and building.get_node("Interior").visible and outer.visible and is_equal_approx(outer.modulate.a, 0.8),
		"E enters building with its exterior at 80 percent opacity")
	check(exterior_art.self_modulate.is_equal_approx(Color(exterior_color.r * 0.75, exterior_color.g * 0.75,
		exterior_color.b * 0.75, exterior_color.a)) and interior_art.self_modulate == interior_color,
		"outdoor art is darkened by 25 percent even inside the cutaway rectangle, while interior art keeps its own color")
	var interior_exit = building.get_node("Interior/出口")
	native.player_x = building.position.x
	native.refresh_scene()
	native.moved.emit()
	check(interior_exit.outline != null and interior_exit.outline.hovered and not building.outline.visible,
		"the cutaway exit gains the outline while the outside entrance loses it")
	check(is_equal_approx(float(interior_exit.outline.visual.material.get_shader_parameter("outline_width")), 3.0)
		and not interior_exit.outline.visual.material.get_shader_parameter("outline_staggered_waves"),
		"the separate exit marker keeps the standard single-wave outline")
	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("building-interior.png"))
	var interior_item = building.get_node("Interior/饮用水")
	check(interior_item.get_node("Art").texture == icon, "indoor and outdoor items show the same marker")
	native.player_x = building.position.x + interior_item.position.x
	native.refresh_scene()
	check(native.in_reach(interior_item) and interior_item.outline == null,
		"indoor ground loot also stays unoutlined while in reach")
	press_e()
	check(not interior_item.visible and home.state.inventory.size() == 2, "building interior has working loot")
	native.player_x = building.position.x
	press_e()
	check(native.inside == null and building.get_node("Exterior").visible and is_equal_approx(native.world_hero.position.y, arrival_position.y),
		"interior exit restores the outside facade and walking height")
	check(is_equal_approx(outer.modulate.a, 1.0) and exterior_art.self_modulate.is_equal_approx(exterior_color),
		"exit restores the facade opacity and clears exterior dimming")
	var garage_entry = street_one.get_node("Middle/地库入口")
	var garage := street_one.get_node("Middle/地库") as Street
	var map_count := native.world.get_child_count()
	var above_y := native.camera_y
	native.player_x = garage_entry.position.x
	press_e()
	var paused_time: int = home.state.remaining_ms()
	home.state.trip_deadline_ms = Time.get_ticks_msec() - 5000
	check(native.active_garage == garage and native.current_street == street_one and street_one.visible and native.world.get_child_count() == map_count,
		"the garage remains a child of the visible street without replacing or adding a map")
	check(paused_time > 0 and home.state.remaining_ms() == paused_time, "garage pauses radiation time")
	native._process(0.1)
	check(native.camera_y > above_y and native.camera_y < garage.position.y + garage.camera_center_y,
		"the camera pans smoothly down within the street")
	native.player_x = street_one.to_local(garage.get_node("Middle/汽车").global_position).x
	press_e()
	var vehicle_panel: Control = home.vehicle_panel
	var panel_layer := vehicle_panel.get_canvas_layer_node() if vehicle_panel != null else null
	check(panel_layer != null and panel_layer.layer > 0,
		"the garage vehicle panel opens in a canvas above the scenery")
	if vehicle_panel != null: vehicle_panel.get_node("Close").pressed.emit()
	check(home.vehicle_panel == null and not native.inspecting_vehicle, "closing the vehicle panel restores movement")
	var exit = garage.get_node("Middle/地库出口")
	var exit_area: Area2D = exit.get_node("Interaction")
	native.player_x = street_one.to_local(exit_area.global_position).x
	exit_area.position.x -= 180.0
	check(not native.in_reach(exit), "the old exit position stops triggering after moving the interaction area")
	native.player_x = street_one.to_local(exit_area.global_position).x
	check(native.in_reach(exit), "moving the interaction area makes the new position usable")
	native.refresh_scene()
	var sign := garage.get_node("Middle/出口标记") as Sprite2D
	check(sign.texture.resource_path.ends_with("/yangpu/arrow_box.svg") and exit.get_node(exit.highlight_art) == sign
		and native.in_reach(exit), "authored exit sign points to the usable garage exit")
	var template = load("res://scenes/exploration/authored/pieces/garage_exit.tscn").instantiate()
	check(template.has_node("Interaction/Shape") and template.has_node("Arrival") and not template.has_node("Art"),
		"generic garage exit keeps its interaction and arrival without the old forward arrow")
	template.free()
	press_e()
	check(native.active_garage == null and native.current_street == street_one and home.state.remaining_ms() >= home.state.trip_limit() * 1000 - 100
		and is_equal_approx(native.world_hero.position.y, arrival_position.y),
		"garage exit restores the outdoor height and resets the radiation limit")
	for x in range(-2, 3):
		for y in range(-2, 3):
			var cell := street_one.minimap_cell + Vector2i(x, y)
			if native.map_positions.has(cell): continue
			var extra := Street.new()
			extra.display_name = str(cell)
			native.add_child(extra)
			extra.hide()
			native.map_positions[cell] = extra
	var mini := native.minimap_window()
	check(mini.cells.size() == native.map_positions.size() and mini.cells[Vector2i.ZERO].current and mini.cells.has(Vector2i(2, 0)),
		"minimap contains the entire district, including rooms outside the old 3×3 window")
	native.player_x = south.position.x
	press_e()
	check(native.minimap_window().cells[Vector2i.ZERO].current and native.minimap_window().cells.has(Vector2i.UP)
		and cell_name.text == fushun.display_name, "minimap recenters after the room changes")
	var station = fushun.get_node("Middle/地铁站")
	native.player_x = station.position.x
	press_e()
	var dialog := home.view.get_node_or_null("ConfirmExtractOverlay/ViewportContainer/Viewport/Root3840") as Control
	check(dialog != null and dialog.get_node("Modal/Title").text.contains(station.station_name), "station target comes from its scene instance")
	var target: String = station.station_name
	if dialog != null: dialog.get_node("Modal/OkBtn").pressed.emit()
	await process_frame
	check(home.screen == "cabin" and home.state.station == target,
		"station confirmation returns to the selected station (%s, %s, %s)" % [home.screen, home.state.station, home.status.text if is_instance_valid(home.status) else ""])
	home.state.station = "同济大学"
	home.loadout.heavy = false
	home.use_hotspot("gear")
	home.confirm_departure()
	var area := home.surface_block as Native
	var origin = area.current_street
	var link = origin.get_node("Middle/前往国权路")
	var guoquan = area.destination(link)[0]
	area.player_x = link.position.x
	area.interact()
	check(area.current_street == guoquan, "normal suit reaches Guoquan from Tongji")
	origin = area.current_street
	link = origin.get_node("Middle/前往复旦大学")
	var blocked_room = area.destination(link)[0]
	var seen := area.visited.duplicate()
	area.player_x = link.position.x
	check(area.interaction().get("prompt", "").contains("高级防护服"), "high radiation exit explains suit requirement")
	area.interact()
	check(area.current_street == origin and area.visited == seen, "normal suit cannot walk into Fudan from Guoquan")
	area.change_street(blocked_room, blocked_room.spawn())
	check(area.current_street == origin and area.visited == seen, "direct room switch also respects radiation")
	home.return_to_cabin()

	for pair in [["四平路", "抚顺路"], ["同济大学", "江浦路"]]:
		home.state.station = pair[0]
		home.loadout.heavy = false
		home.use_hotspot("gear")
		home.confirm_departure()
		area = home.surface_block as Native
		origin = area.current_street
		link = origin.get_node("Middle/前往" + pair[1])
		area.player_x = link.position.x
		check(area.interaction().get("prompt", "").contains("高级防护服"), "%s requires advanced suit at street link" % pair[1])
		area.interact()
		check(area.current_street == origin, "normal suit cannot walk into %s" % pair[1])
		home.return_to_cabin()

	home.state.station = "复旦大学"
	home.use_hotspot("gear")
	var prep = home.gear_page().root3840
	var balance: float = home.state.account
	check(prep.get_node("StartBtn").disabled, "normal suit disables high radiation departure")
	check(not prep.get_node("StartFace").visible and prep.get_node("StartLbl").get_theme_color("font_color") == Color("352f45"),
		"blocked departure keeps gray background and dark label")
	home.confirm_departure()
	check(home.screen == "gear" and not home.state.trip_active and home.state.account == balance, "blocked departure costs nothing")
	prep = home.gear_page().root3840
	prep.get_node("SuitHeavyBtn").pressed.emit()
	check(not prep.get_node("StartBtn").disabled, "advanced suit unlocks departure")
	check(prep.get_node("StartFace").visible and prep.get_node("StartFace").color == Color("955144")
		and prep.get_node("StartLbl").get_theme_color("font_color") == Color.WHITE, "available departure uses red background and white label")
	home.confirm_departure()
	area = home.surface_block as Native
	link = area.current_street.get_node("Middle/前往国权路")
	area.player_x = link.position.x
	area.interact()
	check(area.current_street.display_name.contains("国权路"), "advanced suit can leave Fudan for Guoquan")
	link = area.current_street.get_node("Middle/前往五角场")
	var allowed_room = area.destination(link)[0]
	area.player_x = link.position.x
	area.interact()
	check(area.current_street == allowed_room, "advanced suit can walk into Wujiaochang")
	home.return_to_cabin()

	var station_scenes := {
		"四平路": "street_siping_road.tscn",
		"同济大学": "street_tongji_university.tscn",
		"五角场": "street_wujiaochang.tscn",
		"国权路": "street_guoquan_road.tscn",
		"复旦大学": "street_fudan_university.tscn",
		"江湾体育场": "street_jiangwan_stadium.tscn",
		"抚顺路": "street_fushun_road.tscn",
		"江浦路": "street_jiangpu_road.tscn",
	}
	for station_name: String in station_scenes:
		home.state.station = station_name
		home.loadout.heavy = false
		home.use_hotspot("gear")
		if station_name in ["抚顺路", "江浦路", "复旦大学", "五角场"]:
			check(home.gear_page().root3840.get_node("StartBtn").disabled, "%s blocks normal suit at preparation" % station_name)
			var cash: float = home.state.account
			home.confirm_departure()
			check(not home.state.trip_active and home.state.account == cash, "%s refuses direct departure without charging" % station_name)
		if Rail.station_info(station_name).radiation >= 3: home.choose_gear("heavy", true)
		confirm = home.view.get_node("PreparePage/ViewportContainer/Viewport/Root3840/StartBtn")
		confirm.pressed.emit()
		await process_frame
		var station_surface := home.surface_block as Native
		var opens_copy: bool = station_surface != null and station_surface.current_street.scene_file_path.get_file() == station_scenes[station_name]
		var message: String = home.status.text if is_instance_valid(home.status) else home.screen
		check(opens_copy, "%s depart button selects its copied scene (%s)" % [station_name, message])
		if not opens_copy:
			quit(1)
			return
		var station_piece = station_surface.current_street.get_node("Middle/地铁站")
		station_surface.player_x = station_piece.area_bounds(station_surface.current_street, "Interaction/Shape").get_center().x
		press_e()
		dialog = home.view.get_node_or_null("ConfirmExtractOverlay/ViewportContainer/Viewport/Root3840") as Control
		var opened := dialog != null
		if opened: dialog.get_node("Modal/OkBtn").pressed.emit()
		await process_frame
		check(opened and home.screen == "cabin" and home.state.station == station_name,
			"%s station interaction returns to that station's cabin" % station_name)
	home.state.station = "南京东路"
	home.use_hotspot("gear")
	confirm = home.view.get_node("PreparePage/ViewportContainer/Viewport/Root3840/StartBtn")
	check(confirm.disabled and home.status.text == home.NO_AUTHORED_STREET, "stations without an authored entrance explain why departure is unavailable")
	var account: float = home.state.account
	var debt: float = home.state.debt
	var inventory: Array = home.state.inventory.duplicate(true)
	home.confirm_departure()
	check(home.screen == "gear" and home.surface_block == null and not home.state.trip_active
		and home.state.account == account and home.state.debt == debt and home.state.inventory == inventory,
		"direct departure from an unconfigured station keeps inventory, fees and expedition unchanged")
	var availability := Rail.LINE_AVAILABILITY
	var previous := availability.disconnected_lines
	availability.disconnected_lines = PackedInt32Array([10])
	check(Rail.route("国权路", "同济大学").is_empty() and not Rail.line_connected(10), "disconnected line is excluded from routing")
	availability.disconnected_lines = previous
	check(Rail.route("国权路", "同济大学").size() == 2, "reconnecting restores route")
	home.queue_free()
	await process_frame
	print("AUTHORED_STREETS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
