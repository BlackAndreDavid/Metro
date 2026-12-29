extends SceneTree

const State = preload("res://scripts/cabin_state.gd")
const Rail = preload("res://scripts/cabin_map.gd")

var failures := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var capture_dir := OS.get_environment("METRO_CAPTURE_DIR")
	var wait_anim := not capture_dir.is_empty()

	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	current_scene = home
	await process_frame

	home.state.car_power = 300.0
	home.show_map()
	await process_frame
	var map = home.map_scene
	check(is_instance_valid(map) and map.active, "map scene activates from home")
	var rail = map.rail_map
	check(is_instance_valid(rail), "psd rail_map mounted")
	check(rail.interactive_stations.size() == 8, "exactly 8 interactive stations configured")

	var expected_lines := {
		"四平路": [8, 10],
		"抚顺路": [18],
		"江浦路": [8, 18],
		"同济大学": [10],
		"国权路": [10, 18],
		"江湾体育场": [10],
		"复旦大学": [18],
		"五角场": [10],
	}

	# Verify each of the 8 interactive stations centers cleanly, highlights its lines, and updates info panel
	for station in expected_lines:
		map.select_station(station)
		# Wait for 0.36s tween to finish
		for _i in range(30):
			await create_timer(0.02).timeout
		var meta: Dictionary = rail.stations_meta[station]
		var center_psd := Vector2(float(meta.center[0]), float(meta.center[1]))
		var screen_center: Vector2 = rail.map_world.position + center_psd * rail.map_world.scale
		var dist := screen_center.distance_to(Vector2(443.0, 360.0))
		check(dist < 2.0, "%s centered near (443,360), got %s (dist=%.2f)" % [station, screen_center, dist])
		check(is_equal_approx(rail.zoom, 1.0), "%s zoomed to 1.0 PSD scale" % station)

		# Verify highlight lines match station lines
		var want_lines: Array = expected_lines[station]
		for line_key in rail.highlight_groups:
			var lnum := int(line_key) if line_key.is_valid_int() else -1
			var should_vis := lnum in want_lines
			check(rail.highlight_groups[line_key].visible == should_vis, "%s line %s visible=%s expected=%s" % [station, line_key, rail.highlight_groups[line_key].visible, should_vis])

		# Verify panel texts
		var panel = map.view.get_node("InfoPanelViewportContainer/InfoPanelViewport/InfoPanel")
		check(panel.get_node("StationTitle").text.begins_with(station), "%s title updated" % station)
		check(not panel.get_node("StationSubtitle").text.is_empty(), "%s subtitle updated" % station)
		check(panel.get_node("DemandScroll/DemandList").get_child_count() > 0, "%s demand rows populated" % station)
		check(panel.get_node("StockScroll/StockList").get_child_count() > 0, "%s stock rows populated" % station)
		if station in ["抚顺路", "江浦路", "复旦大学", "五角场"]:
			check(panel.get_node("RadiationValue").text == "高", "%s has high radiation on the map" % station)
		if station == "国权路":
			check(panel.get_node("RadiationValue").text == "中", "Guoquan is medium on the map")
		if station == "抚顺路":
			check(panel.get_node("DemandScroll/DemandList").get_child_count() == State.Markets.demand(station).size(), "all Fushun buyers are displayed")
		var caption: String = panel.get_node("MoveLabel").text
		check(caption == "已在本站" if station == home.state.station else caption.contains(station), "%s move button label updated" % station)

		if wait_anim and station in ["四平路", "同济大学", "复旦大学", "江湾体育场"]:
			await process_frame
			await process_frame
			var img := root.get_texture().get_image()
			img.save_png(capture_dir.path_join("godot_%s.png" % meta.slug))

	# Verify specific buy/sell items from user spec
	map.select_station("江浦路")
	await process_frame
	var jpl_demand := State.Markets.demand("江浦路")
	check(jpl_demand.has("gauze") and jpl_demand.has("dressing_pack"), "江浦路 demand includes gauze and dressing_pack")
	var fudan_stock: Dictionary = State.Markets.profile("复旦大学").stock
	check(fudan_stock.has("comm_module"), "复旦大学 stock includes comm_module")
	var jw_profile: Dictionary = State.Markets.profile("江湾体育场")
	check(jw_profile.stock.has("ration") and jw_profile.demand.has("ration"), "江湾体育场 stock and demand include ration")

	# Inspect the starting station for free, then take the tutorial route.
	map.select_station("四平路")
	await process_frame
	var prev_power: float = home.state.car_power
	map.travel()
	check(home.state.station == "四平路" and home.state.car_power == prev_power and map.active, "already at 四平路")
	map.select_station("同济大学")
	map.travel()
	check(home.state.station == "同济大学" and home.state.car_power < prev_power and not map.active, "travel from 四平路 to 同济大学 succeeded")

	home.queue_free()
	await process_frame
	print("PSD_MAP_UI: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("PSD_MAP_UI_OK")
	quit(1 if failures else 0)
