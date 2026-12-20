extends SceneTree
const Rail=preload("res://scripts/cabin_map.gd")
const Catalog=preload("res://scripts/content/network_catalog.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:failures+=1;push_error(message)
func _initialize()->void:call_deferred("run")
func run()->void:
	check(Rail.reload_network(),"shared editor JSON loads without a running web server")
	var document:=Catalog.read_network()
	check(document.stations.size()>=74 and document.lines.size()>=5,"existing station map migrates completely")
	check(Rail.route("同济大学","四平路")==["同济大学","四平路"],"original adjacency preserved")
	check(Rail.route("同济大学","南京东路").size()>2,"original cross-station routes remain available")
	var original_lines:Array=Rail.LINES.duplicate(true)
	var state = preload("res://scripts/cabin_state.gd").new()
	var power: float = state.car_power
	var reachable := Rail.routes_from("四平路")
	for closed in ["四川北路", "邮电新村"]:
		check(Rail.routes_from(closed).is_empty() and not reachable.has(closed), "no entry or departure at " + closed)
		check(not state.travel_to(closed, 1) and state.station == "四平路" and state.car_power == power, "no direct travel or fare at " + closed)
		check(state.extraction_cost(closed) < 0 and not state.has_charger(closed), "no pickup or charging at " + closed)
		Rail.LINES = [[10, "abcdef", ["四平路", closed, "同济大学"]]]
		check(Rail.route("四平路", "同济大学").is_empty(), "a closure cannot create a shortcut via " + closed)
	# A bend-only route cannot create false travel connections or crash BFS.
	Rail.LINES=[[90,"abcdef",[Vector2(0,0),Vector2(100,100)]],[91,"aabbcc",["同济大学",Vector2(200,100),"南京东路"]]]
	check(Rail.route("同济大学","南京东路")==["同济大学","南京东路"],"edited topology ignores decorative bends when computing travel")
	check(Rail.route("同济大学","四平路").is_empty(),"deleted route links stop being traversable")
	Rail.LINES=[[91,"aabbcc",["同济大学","四平路","南京东路","同济大学"]]]
	check(Rail.route("同济大学","南京东路")==["同济大学","南京东路"],"new closed route connects last and first stops")
	Rail.LINES=original_lines
	var page = load("res://scenes/map/network_page.tscn").instantiate()
	root.add_child(page)
	var map = page.get_node("MapViewport/RailMap")
	map.setup_psd("同济大学","四平路")
	check(not map.is_interactive_station("邮电新村") and not map.is_interactive_station("四川北路"), "closed stations have no hotspots")
	for name in map.interactive_stations:
		check(name in reachable, "open station reachable from Siping: " + name)
	check(map.map_world.get_node("LineGreyLayer").get_child_count()>0,"official artwork loads without the retired map texture")
	check(map.hotspots_layer.get_child_count()==map.interactive_stations.size(),"official station positions create the clickable destinations")
	await process_frame
	page.queue_free();await process_frame
	if failures==0:print("NETWORK_RUNTIME_OK")
	quit(1 if failures else 0)
