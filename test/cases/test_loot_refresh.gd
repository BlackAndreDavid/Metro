extends SceneTree
## Small in-memory authored rooms use the production registration, rolls and grid paths.
const State = preload("res://scripts/cabin_state.gd")
const Surface = preload("res://scripts/exploration/authored_surface.gd")
const Piece = Surface.Piece
const Refresh = State.Refresh
const Loot = preload("res://scripts/exploration/loot_table.gd")
const Items = State.ItemCatalog
var checks := 0
var failures := 0
var slot := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)

func start(s) -> void:
	check(s.depart({"inventory_tools":true, "heavy":false, "crowbar":false}, 1) == "", "start trip")

func point(room, id: String, cycle: int, chance := 1.0, condition := 0):
	var p = Piece.new()
	p.kind = Piece.Kind.PICKUP
	p.stable_id = id
	p.item_kind = "aaa"
	p.refresh_policy = cycle
	p.spawn_chance = chance
	p.once_condition = condition
	room.add_child(p)
	return p

func register(s, room) -> Array:
	var g = Surface.new()
	g.state = s
	s.trip_loot.clear()
	s.trip_loot_keys.clear()
	g.register_area(room, "test_room")
	var results := []
	for i in s.trip_loot.size(): results.append(s.ground_kind(i))
	check(g.warnings.is_empty(), str(g.warnings))
	g.free()
	return results

func restore(s, tomorrow := false):
	var err: int = s.save_next_day(slot) if tomorrow else s.save_current(slot)
	var copy = State.new()
	check(err == OK and copy.load_cabin(slot, State.Rail.STATIONS.keys()), "read cycle state")
	return copy

func cycles() -> void:
	var room = Surface.Street.new()
	point(room, "never", 1, 0)
	var daily = point(room, "daily", 1)
	point(room, "trip", 2)
	point(room, "forty", 1, 0.4)
	point(room, "legacy", 0, 0.4)
	point(room, "one", 3, 0.4)
	var s = State.new()
	s.account = 3000
	var hits := 0
	start(s)
	for seed_value in 1024:
		s.world_seed = seed_value
		var a = register(s, room)
		if a[3] == "aaa": hits += 1
		var legacy: bool = s.station_roll("test_room/legacy", "native-scene-loot", 9999) < 4000
		check(a[0] == "" and a[1] == "aaa" and a[2] == "aaa" and (a[4] != "") == legacy, "probability boundaries & old seed")
		check(a == register(s, room), "same trip stable across re-entry")
	print("DAILY 40%: ", hits, "/1024")
	check(hits > 345 and hits < 475, "40 percent over seeds")
	var initial = register(s, room)
	s.collected["unrelated"] = [0]
	check(s.pick_up_ground(1) and s.pick_up_ground(2), "pick daily and per-trip")
	daily.position.x += 40
	daily.name = "renamed"
	var again = register(s, room)
	check(again[1] == "" and again[2] == "" and again[3] == initial[3], "no reroll on rename, move or revisit")
	s.extract_at(s.station)
	check(s.collected.has("unrelated"), "keep other short-term records")
	var seq: int = s.content_flags[Refresh.DEPARTURES]
	check(s.depart({"heavy":false}, 3) != "" and s.content_flags[Refresh.DEPARTURES] == seq, "failed launch does not advance")
	s = restore(s)
	s.station = "同济大学"
	start(s)
	again = register(s, room)
	check(again[1] == "" and again[2] == "aaa" and again[3] == initial[3] and s.content_flags[Refresh.DEPARTURES] == seq+1, "day survives save, trip renewed")
	s.extract_at(s.station)
	var flags: Dictionary = s.content_flags.duplicate(true)
	check(s.save_next_day(slot.path_join("blocked.json")) != OK and flags == s.content_flags, "failed overnight save preserves daily flags")
	s = restore(s, true)
	start(s)
	check(register(s, room)[1] == "aaa", "next day reset")
	s.end_trip()
	room.free()

func instances() -> void:
	var room = Surface.Street.new()
	point(room, "collect", 3, 1, 0)
	point(room, "left", 3, 1, 1)
	point(room, "right", 3, 1, 1)
	var quest = point(room, "quest", 3, 1, 2)
	quest.required_flag = "open"
	quest.completion_flag = "done/test"
	var cabinet = point(room, "cabinet", 3, 1, 1)
	cabinet.kind = Piece.Kind.CABINET
	cabinet.loot_weights["aaa"] = 1.0
	cabinet.loot_rolls = 3
	var s = State.new()
	s.account = 3000
	start(s)
	check(register(s, room) == ["aaa","aaa","aaa","","aaa","aaa","aaa"], "flag gated, independent weighted slots")
	s.mark_story("open")
	check(s.ground_kind(3) == "aaa", "gate does not consume chance")
	check(s.pick_up_ground(0), "collection")
	var drop: int = s.trip_loot.size()
	check(s.drop_on_ground({"source":"bag","id":s.inventory.back().id}, drop), "drop collection")
	check(s.place({"source":"ground","id":1,"rotated":false}, "pocket", Vector2i(4,0)), "manual placement")
	check(s.pick_up_ground(2), "second source")
	var discarded = {"source":"bag","id":s.inventory.back().id}
	check(s.drop_on_ground(discarded, drop+1) and s.pick_up_ground(drop+1) and s.drop_on_ground(discarded, drop+1), "drop, pick and discard exact instance")
	check(s.pick_up_ground(3) and s.pick_up_ground(5), "take quest and middle cabinet slot")
	var quest_id: int = s.inventory[-2].id
	check(s.extract_at(s.station) == "" and s.auto_place({"source":"bag","id":quest_id}, "locker") == "", "store quest instance")
	s.sort_container("locker")
	s = restore(s)
	start(s)
	check(register(s, room) == ["","","aaa","","aaa","","aaa"], "independent same kind & slots, quest in storage")
	s.extract_at(s.station)
	for e in s.locker:
		if e.get("loot_source") == "point/test_room/quest":
			check(s.auto_place({"source":"locker","id":e.id}, "bag") == "", "transfer after load")
			break
	start(s)
	register(s, room)
	for e in s.inventory:
		if e.get("loot_source") == "point/test_room/quest":
			check(s.drop_on_ground({"source":"bag","id":e.id}, 7), "lose quest item")
			break
	s.extract_at(s.station)
	start(s)
	check(register(s,room)[3] == "aaa", "quest instance truly lost")
	s.mark_story("done/test")
	check(s.ground_kind(3) == "", "completed flag hides source")
	s.mark_story("done/test", false)
	check(s.ground_kind(3) == "", "completion is permanent after plot flag is retired")
	s.extract_at(s.station)
	s = restore(s, true)
	start(s)
	check(register(s,room) == ["","","aaa","","aaa","","aaa"], "three completion types persisted")
	s.end_trip()
	room.free()

func installed() -> void:
	var s = State.new()
	var room = Surface.Street.new()
	point(room,"cell",3,1,1)
	var lamp = State.Recovery.locate(s,"flashlight")
	check(s.auto_place({"source":lamp.container,"id":lamp.entry.id},"pocket").is_empty(),"equip flashlight")
	start(s)
	register(s,room)
	s.pick_up_ground(0)
	var battery = s.inventory.back()
	s.install_battery(battery)
	check(s.equipped_flashlight().get("cell_source") == "point/test_room/cell","installed instance retains provenance")
	s.extract_at(s.station)
	start(s)
	check(register(s,room)[0] == "", "installed battery recovered")
	s.end_trip()
	room.free()

func catalog() -> void:
	var s = State.new()
	var sheet: String = Items.sheet_path
	for use_sheet in [false,true]:
		Items.sheet_path = sheet if use_sheet else "user://missing_sheet.xlsx"
		Items.sheet_hash = ""
		Items.overrides = {}
		var definitions = Items.resources()
		check(Items.permit_errors.is_empty() and Items.reserved(State.Recovery.DRUG) and Items.reserved(State.Recovery.permit()), "catalog sheet " + str(use_sheet))
		check(definitions[State.Recovery.DRUG].texture != null and definitions[State.Recovery.permit()].texture != null and definitions[State.Recovery.DRUG].texture != definitions[State.Recovery.permit()].texture, "two valid icons")
	check(not Items.reserved("meds") and s.add_supply("meds","bag"), "ordinary meds")
	var pool := {"choices":[{"kind":State.Recovery.DRUG,"weight":1},{"kind":State.Recovery.permit(),"weight":2}]}
	check(Loot.roll(s, pool, "四平路",0) == "", "exclude protected items from pools")

func run() -> void:
	slot = OS.get_user_data_dir().path_join("test-refresh-" + str(Time.get_ticks_usec()) + ".json")
	catalog()
	cycles()
	instances()
	installed()
	print("REFRESH: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
