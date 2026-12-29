extends SceneTree

const State = preload("res://scripts/cabin_state.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const Loot = preload("res://scripts/exploration/loot_table.gd")
const Zone = preload("res://scenes/exploration/authored/pieces/story_zone.tscn")
const Special = preload("res://scenes/exploration/authored/pieces/special_pickup.tscn")
var checks := 0
var failures := 0
var home

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func tick() -> void:
	await process_frame
	await process_frame

func check_salvage() -> void:
	var state := State.new()
	check(state.add_supply("wrench", "locker"), "old save owns a wrench")
	var old := state.save_data().duplicate(true)
	old.version = 23
	old.erase("vehicle_removed")
	old.erase("daily_special")
	check(state.load_data(old, Rail.STATIONS.keys()) and state.vehicle_remaining("car", "bolts") == 10, "old save starts intact")
	var tool: Dictionary = state.locker.filter(func(e): return e.kind == "wrench")[0]
	check(state.auto_place({"source":"locker","id":tool.id,"rotated":false}, "pocket") == "", "equip wrench")
	state.auto_repair_level = 3
	state.account = 1000
	state.depart({"heavy":false,"inventory_tools":true}, 0)
	state.inventory.clear()
	state.vehicle_totals["other"] = {"bolts": 2}
	for i in 10:
		check(state.salvage_vehicle_part("car","bolts") == "" and state.vehicle_remaining("car","bolts") == 9-i, "one bolt per action")
	check(state.supply_count("bolts")==10 and state.salvage_vehicle_part("car","bolts")!="", "cannot exceed supply")
	check(state.vehicle_remaining("other","bolts")==2 and state.vehicle_remaining("other","tire")==0, "independent car configuration")
	while state.add_supply("aaa","bag"): pass
	check(state.salvage_vehicle_part("other","bolts")!="" and state.vehicle_remaining("other","bolts")==2,"full pack preserves part")
	state.inventory.clear()
	check(state.salvage_vehicle_part("car","engine")=="" and state.vehicle_part_taken("car","engine"),"single engine")
	state.end_trip()
	state.collected["street-special/test"] = [0]
	var clone := State.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.save_data()))
	check(clone.load_data(saved, Rail.STATIONS.keys()) and clone.collected.has("street-special/test") and clone.vehicle_part_taken("car","bolts"),"same-day save roundtrip")
	saved.vehicle_removed.car.bolts = -1
	check(not clone.load_data(saved,Rail.STATIONS.keys()), "reject invalid part counts")
	var file := "user://test-street-%d.json" % OS.get_process_id()
	check(state.save_next_day(file)==OK and state.collected.is_empty() and state.vehicle_part_taken("car","engine"),"day change only refreshes ordinary loot")
	check(clone.load_cabin(file, Rail.STATIONS.keys()) and clone.collected.is_empty() and clone.vehicle_part_taken("car","engine"),"overnight save reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func check_pack_hint() -> void:
	var s := State.new()
	s.depart({"heavy":false,"inventory_tools":true}, 0)
	var hints := []
	s.story_event.connect(func(event): hints.append(event))
	s.trip_loot.assign(["aaa","aaa","aaa"])
	while s.add_supply("aaa","bag"): pass
	check(s.pick_up_ground(0) and not hints.has("small_bag_full"),"pocket fallback precedes pack hint")
	while s.add_supply("aaa","pocket"): pass
	s.backpack_item.kind = "large_backpack"
	while s.add_supply("aaa","bag"): pass
	check(not s.pick_up_ground(1) and not hints.has("small_bag_full"),"large pack never triggers upsell")
	s.backpack_item.kind = "small_backpack"
	check(not s.pick_up_ground(-1) and not hints.has("small_bag_full"),"invalid slot never triggers hint")
	s.trip_deadline_ms = 0
	check(not s.pick_up_ground(2) and not hints.has("small_bag_full"),"timeout never triggers hint")

func check_loot() -> void:
	var s := State.new()
	var point = Special.instantiate()
	s.world_seed = 128
	point.loot_weights.assign({"tools":1.0, "engine":100.0, "controller":999.0})
	point.red_weights.assign({"controller":1.0, "engine":999.0})
	var draws := [0,0,0]
	var valid := true
	for i in 1000:
		var id := "point/"+str(i)
		for level in [1,2,3]:
			var item := Loot.special_pickup(s,point,id,level)
			if item == "controller": draws[level-1] += 1
			elif item != "tools": valid = false
	print("red draws/1000 ",draws)
	check(valid and draws[0]==0 and draws[1]>0 and draws[2]>draws[1],"graded pools exclude engine and respect weights")
	point.red_high = 100
	check(Loot.special_pickup(s,point,"forced",3)=="controller", "manual 100 percent red")
	point.free()

func check_suit_cells(surface) -> void:
	var rooms := {
		"street_siping_road": "地库/Middle", "street_tongji_university": "地库/Middle",
		"street_wujiaochang": "地库/Middle", "street_fushun_road": "建筑1/Interior",
		"street_fudan_university": "建筑1/Interior",
	}
	var s = home.state
	var found := 0
	for id in surface.rooms:
		var street = surface.rooms[id]
		for point in surface.loot_slots:
			if not street.is_ancestor_of(point) or point.item_kind != "suit_cell": continue
			found += 1
			check(rooms.has(id) and point.get_parent() == street.get_node_or_null("Middle/" + rooms[id]), id + " intended indoor cell")
			var rate := 1.0 if id == "street_siping_road" else 0.3
			check(not point.special_loot and not point.story_pickup and is_equal_approx(point.spawn_chance, rate), id + " ordinary suit cell")
			var slot: int = surface.loot_slots[point]
			var rolled: bool = s.station_roll(surface.LOOT[slot].id, "native-scene-loot", 9999) < roundi(rate * 10000)
			check(s.ground_kind(slot) == ("suit_cell" if rolled else ""), id + " daily availability")
			rooms.erase(id)
	check(found == 5 and rooms.is_empty(), "one guaranteed cell and four alternating cells")

func check_zones() -> void:
	var s = home.state
	var d = home.story
	s.station = "同济大学"
	s.account = 1000
	s.mark_story("independent")
	s.mark_story("done/D01")
	s.mark_story("done/F01")
	d.start()
	home.loadout = {"light":false,"heavy":true,"wrench":false,"crowbar":false}
	home.confirm_departure()
	await tick()
	var surface = home.surface_block
	check_suit_cells(surface)
	var original_street = surface.current_street
	var special_count := 0
	for room in surface.rooms.values():
		var point = room.get_node_or_null("Middle/特殊物资")
		if not point: continue
		special_count += 1
		var slot: int = surface.loot_slots[point]
		var station: String = surface.street_stations[room][0]
		var expected := Loot.special_pickup(s,point,surface.LOOT[slot].id,Rail.station_info(station).radiation)
		check(expected!="" and expected==s.ground_kind(slot) and expected==point.item_kind,station+" uses local radiation")
		surface.change_street(room, room.to_local(point.global_position))
		surface.refresh_scene()
		check(surface.can_take(slot) and surface.interaction().get("piece") == point,station+" actually reachable with E")
		var original: String = s.station
		s.station = "四平路"
		check(Loot.special_pickup(s,point,surface.LOOT[slot].id,Rail.station_info(station).radiation)==expected,"daily roll independent of departure")
		s.station = original
	check(special_count==6,"six configured points")
	var pickup = surface.current_street.get_node("Middle/特殊物资")
	var picked_slot: int = surface.loot_slots[pickup]
	var picked_kind: String = s.ground_kind(picked_slot)
	var count: int = s.supply_count(picked_kind)
	surface.interact()
	await tick()
	check(s.ground_kind(picked_slot)=="" and s.supply_count(picked_kind)==count+1 and s.collection_key(picked_slot).begins_with("street-special/"),"E collects exactly the rolled item")
	surface.change_street(original_street, Vector2(1200,874))
	var street = surface.current_street
	var z = Zone.instantiate()
	z.position = Vector2(1200,874)
	z.dialogue_id = "LocalText"
	z.required_flag = "done/F01"
	z.resident_only = true
	z.required_item = "water"
	z.frequency = 2
	z.presentation = 2
	d.book.nodes.LocalText = {"title":"test","lines":[{"character":"player","text":"test"}],"style":"radio"}
	street.get_node("Middle").add_child(z)
	surface.place_player(1200)
	await tick()
	check(d.active_id=="","resident gate")
	s.mark_story("resident")
	await tick()
	check(d.active_id=="LocalText" and d.ui.style=="portrait", "walk into zone with portrait override")
	d.advance()
	await tick()
	check(d.zone_rule(z).is_empty() and d.active_id=="", "daily lock and no reentry loop")
	s.day += 1
	check(not d.zone_rule(z).is_empty(),"daily unlock")
	z.trigger_mode = 1
	z.presentation = 1
	z.frequency = 3
	z.interaction_caption = "测试交谈"
	z.position.x = 2550
	surface.place_player(2550)
	await tick()
	check(d.active_id=="" and surface.interaction().get("caption")=="测试交谈","press E prompt")
	surface.interact()
	await tick()
	check(d.active_id=="LocalText" and d.ui.style=="radio", "E triggers follow text")
	d.advance()
	await tick()
	check(not d.zone_rule(z).is_empty(), "repeat zone remains available")
	z.trigger_mode = 2
	z.position.x = 910
	z.pickup_kind = "water"
	z.frequency = 1
	z.stable_id = "water_test"
	surface.place_player(910)
	await tick()
	check(d.active_id=="","standing in pickup zone alone does nothing")
	var slot: int = surface.loot_slots[street.get_node("Middle/路边饮用水")]
	check(s.pick_up_ground(slot),"fresh pickup")
	await tick()
	check(d.active_id=="LocalText","pickup zone triggered after successful transfer")
	d.advance()
	s.day += 1
	check(d.zone_rule(z).is_empty(),"one-shot lock persists next day")
	s.end_trip()
	home.show_cabin()
	await tick()
	var clone := State.new()
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(s.save_data()))
	check(clone.load_data(snapshot,Rail.STATIONS.keys()) and clone.story.keys().any(func(k): return k.ends_with("/water_test")),"zone state survives reload")

func run() -> void:
	root.size = Vector2i(1280,720)
	check_salvage()
	check_pack_hint()
	check_loot()
	home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview",true)
	root.add_child(home)
	if home.screen=="rules": home.dismiss_rules()
	await tick()
	await check_zones()
	home.queue_free()
	await tick()
	print("STREET_CONTENT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
