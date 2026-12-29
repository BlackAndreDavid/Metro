extends SceneTree
## Actual B1 point registration and cabin inventory operations, isolated save directory.
const State = preload("res://scripts/cabin_state.gd")
const R = preload("res://scripts/core/medicine_recovery.gd")
const Quests = preload("res://scripts/core/quest_system.gd")
const Surface = preload("res://scripts/exploration/authored_surface.gd")
const Lobby = preload("res://scenes/exploration/authored/street_xh_lobby.tscn")
const Rail = State.Rail
const CERT := "med_recovery_permit"
const JP := "江浦路"
const FS := "抚顺路"
const SRC := "point/street_xh_lobby/garage/xh_b1/xh_b1_med_01"
var checks := 0
var failures := 0
var folder: String
var seen := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)

func fresh(ordered := false):
	var s := State.new()
	s.station = FS
	s.account = 4000
	s.car_power = 500
	s.story.enabled = true
	s.mark_story("independent")
	if ordered:
		s.mark_story("appointment")
		R.finish_meeting(s)
	return s

func save_read(s, name: String, tomorrow := false):
	var path := folder.path_join(name + ".json")
	var err: int = s.save_next_day(path) if tomorrow else s.save_current(path)
	var copy := State.new()
	check(err == OK and copy.load_cabin(path, Rail.STATIONS.keys()), "recover " + name)
	return copy

func start(s, expected := true) -> void:
	s.station = JP
	var problem: String = s.depart({"inventory_tools":true, "heavy":true, "crowbar":false}, 3)
	check(problem.is_empty(), "depart " + problem)
	var g := Surface.new()
	g.state = s
	s.trip_loot.clear()
	var room = Lobby.instantiate()
	var b1 = room.get_node("Middle/地库")
	g.register_area(b1, room.identity() + "/garage/" + b1.street_id, room)
	check(g.warnings.is_empty() and s.trip_loot_keys == [SRC], "stable B1 ID")
	check(s.ground_kind(0) == (R.DRUG if expected else ""), "B1 availability " + str(expected))
	room.free()
	g.free()

func take(s, target := "bag") -> void:
	var place: Dictionary = s.first_free_placement(R.DRUG, target)
	check(not place.is_empty() and s.place({"source":"ground", "id":0, "rotated":false}, target, place.cell), "drag B1 into " + target)
	check(s.ground_kind(0) == "" and not s.pick_up_ground(0), "source can be taken only once")

func move(s, kind: String, target: String) -> void:
	var found := R.locate(s, kind)
	check(not found.is_empty() and s.auto_place({"source":found.container,"id":found.entry.id}, target) == "", "move " + kind + " to " + target)

func fill(s) -> void:
	for container in ["bag", "pocket"]:
		while s.add_supply("aaa", container): pass

func todo(s) -> String:
	return Quests.get_visible_quests(s).back().progress_text

func blocked_actions(s, kind: String) -> void:
	var thing := R.locate(s, kind)
	var payload := {"source":thing.container, "id":thing.entry.id, "rotated":false}
	for slot in ["backpack","active","battery"]:
		check(not s.place(payload, slot, Vector2i.ZERO), "no bypass via " + slot)
	check(s.sell(payload.id) == 0 and s.market_offer("stock", kind).is_empty() and not s.add_supply(kind, "locker"), "no sale or mint")

func ordered_route() -> void:
	var s = fresh(true)
	blocked_actions(s, CERT)
	R.finish_meeting(s)
	check(s.supply_count(CERT) == 1 and "新华医院" in todo(s), "single issue")
	s = save_read(s, "permit")
	start(s)
	check(s.trip_permits.has(CERT) and s.save_current(folder.path_join("blocked.json")) == ERR_BUSY, "carried at departure and saves blocked")
	take(s)
	check("携药返回" in todo(s), "return todo")
	var pos: Dictionary = R.locate(s, R.DRUG).entry.duplicate()
	var before: Dictionary = s.save_data().duplicate(true)
	check(s.extract_at(FS) != "" and s.extract_at("无效站") != "", "no pickup rights")
	check(s.save_data() == before and not R.released(s), "no checkpoint on refusal")
	s.mark_story("pickup_unlocked")
	s.car_power = 0
	check(s.extract_at(FS) != "" and s.extract_at("无效站") != "" and s.supply_count(CERT) == 1 and R.record(s).is_empty(), "insufficient power and invalid destination")
	s.car_power = 500
	check(s.extract_at(JP) == "" and R.released(s) and s.supply_count(CERT) == 0 and R.locate(s, R.DRUG).entry == pos, "cleared in place")
	blocked_actions(s, R.DRUG)
	check(not s.equip_active(pos.id).is_empty(), "active shortcut blocked")
	check(not R.can_deliver(s) and "核销" in s.checkpoint_notice, "no remote delivery")
	move(s, R.DRUG, "locker")
	s.sort_container("locker")
	s = save_read(s, "cleared")
	var repaired = preload("res://scripts/core/save_repair.gd").repair(s.save_data(), Rail.STATIONS.keys())
	check(repaired.has("data") and repaired.data.locker.any(func(e): return e.get("loot_source") == SRC), "repacking preserves source and clearance")
	s.station = FS
	check("储物柜" in todo(s) and not R.can_deliver(s) and R.reissue(s) == "", "locker is not carried")
	start(s, false)
	check(s.extract_at(JP) == "" and R.released(s) and s.checkpoint_notice == "", "stored drug retained")
	move(s, R.DRUG, "bag")
	start(s, false)
	check(s.extract_at(FS) == "" and R.can_deliver(s) and s.checkpoint_notice == "", "no second permit")
	var old: float = s.account
	R.deliver(s)
	var after: Dictionary = s.save_data().duplicate(true)
	R.deliver(s)
	R.reissue(s)
	check(s.save_data() == after and s.supply_count(R.DRUG) == 0 and R.reward_pending(s) and s.account == old, "delivery idempotent, no payment")
	var day: int = s.day
	s = save_read(s, "delivered", true)
	check(R.reward_pending(s) and s.content_flags[R.DAY] == day, "day and pending reward survive")
	start(s, false)
	s.fail_trip()
	check(s.has_story(R.DONE) and not R.issue_pending(s), "never reopen delivered")
	# Derive both older formats from an actual receipt, with no invented completion.
	var old_save: Dictionary = s.save_data().duplicate(true)
	old_save.content_flags.erase(R.DAY)
	var transition := State.new()
	check(transition.load_data(old_save, Rail.STATIONS.keys()) and R.reward_pending(transition) and not R.next_message(transition), "old undated delivery is recognized today")
	var base_day: int = transition.day
	transition = save_read(transition, "old-delivery", true)
	check(R.next_message(transition) and transition.content_flags[R.DAY]==base_day,"first recognition kept through rest and reload")
	old_save.story["day/L01"] = day
	transition = State.new()
	check(transition.load_data(old_save, Rail.STATIONS.keys()) and transition.content_flags[R.DAY]==day and R.next_message(transition),"recover historical delivery date")
	check(not R.receive_module(s) and R.reward_pending(s), "reward stays claimable outside clinic")
	s.station = FS
	check(R.receive_module(s) and not R.reward_pending(s) and not R.receive_module(s), "one reward receipt")
	check(R.install_module(s) and not R.install_module(s) and not s.has_story("online") and not s.has_story("done/M01"), "installation independent of chat and ending")

func early_route() -> void:
	var s = fresh()
	s.mark_story("pickup_unlocked")
	start(s)
	take(s)
	var n: int = s.supply_count("aaa")
	var cost: int = s.extraction_cost(FS)
	check(s.extract_at(FS) == "" and s.car_power == 500-cost and s.supply_count("aaa") == n, "actual extraction and ordinary items")
	check(R.held_at(s) == FS and FS in s.checkpoint_notice and not s.has_story("meeting"), "early held, not commissioned")
	s = save_read(s, "held", true)
	start(s, false)
	s.extract_at(FS)
	var before: Dictionary = s.save_data().duplicate(true)
	R.claim(s)
	check(s.save_data() == before, "no certificate no change")
	R.finish_meeting(s)
	check(FS in todo(s) and "医院" not in todo(s), "skip hospital while held")
	s.station = JP
	before = s.save_data().duplicate(true)
	R.claim(s)
	check(s.save_data() == before, "wrong station no change")
	s.station = FS
	fill(s)
	var old := R.locate(s, CERT)
	var serial: int = s.content_flags[s.Refresh.DEPARTURES]
	check("取回" in R.claim(s), "same stop full bag claim")
	var box := R.locate(s, R.DRUG)
	check(not box.is_empty() and old.container == box.container and old.entry.x == box.entry.x and old.entry.y == box.entry.y, "same cell")
	before = s.save_data().duplicate(true)
	R.claim(s)
	check(s.save_data() == before and s.content_flags[s.Refresh.DEPARTURES] == serial, "repeat no-op, no trip consumed")
	s = save_read(s, "claimed")
	check(R.can_deliver(s) and R.held_at(s) == "" and s.supply_count(CERT) == 0, "same stop can deliver after reload")
	R.deliver(s)
	check(s.has_story(R.DONE), "same stop complete")

func forgotten() -> void:
	var s = fresh(true)
	start(s)
	check(s.extract_at(JP) == "" and s.supply_count(CERT) == 1, "empty trip keeps certificate")
	for container in ["preparation","locker"]:
		move(s, CERT, container)
		s.station = FS
		R.reissue(s)
		check(s.supply_count(CERT) == 1 and not R.issue_pending(s), "no duplicates in " + container)
	start(s)
	take(s)
	check(not s.trip_permits.has(CERT) and s.extract_at(JP) == "" and R.held_at(s) == JP and s.supply_count(CERT) == 1, "stored permit not accepted")
	move(s, CERT, "pocket")
	R.claim(s)
	check(R.released(s) and R.locate(s, R.DRUG).container == "pocket", "pocket claim")
	s = fresh(true)
	start(s)
	take(s)
	check(s.drop_on_ground({"source":"bag", "id":R.locate(s, CERT).entry.id}, 1), "discard certificate")
	s.extract_at(JP)
	check(R.held_at(s) == JP and R.issue_pending(s), "carried at depart but not on return")

func discard() -> void:
	var s = fresh(true)
	s.surface_pickup.connect(func(_slot, _kind): seen += 1)
	start(s)
	check(s.pick_up_ground(0), "quick pickup")
	var selection := {"source":"bag", "id":R.locate(s, R.DRUG).entry.id}
	check(s.drop_on_ground(selection, 1) and s.ground_kind(0).is_empty() and s.pick_up_ground(1) and seen == 1, "drop/recover once without replay")
	check(s.drop_on_ground(selection, 1) and s.extract_at(JP) == "" and R.record(s).is_empty(), "lost before recovery")
	start(s)
	take(s)
	s.extract_at(JP)
	start(s, false)
	check(s.drop_on_ground({"source":"bag", "id":R.locate(s, R.DRUG).entry.id}, 1), "drop released box")
	s.extract_at(JP)
	check(R.record(s).is_empty() and R.issue_pending(s), "lost released box reopens")
	start(s)
	s.end_trip()
	check(R.record(s).is_empty(), "plain cleanup no checkpoint")

func timeout() -> void:
	for scenario in ["lost", "held", "both"]:
		var s = fresh(true)
		if scenario != "held": move(s, CERT, "pocket")
		start(s)
		take(s, "bag" if scenario == "lost" else "pocket")
		s.trip_deadline_ms = 0
		check(s.extract_at(JP) != "" and R.record(s).is_empty(), "timeout blocks normal extract")
		check(s.fail_trip() == 200 and s.backpack_item.is_empty(), "timeout penalties")
		match scenario:
			"lost": check(R.record(s).is_empty() and s.supply_count(CERT) == 1, "lost box kept permit")
			"held": check(R.held_at(s) == JP and R.issue_pending(s), "pocket box bag permit")
			"both": check(R.released(s) and s.supply_count(CERT) == 0, "both survived")
		s = save_read(s, "rescue-" + scenario)
		start(s, scenario == "lost")
		if scenario=="lost":
			take(s, "pocket")
			check(s.extract_at(JP).is_empty() and R.released(s) and s.content_flags[R.CHECK]=="K02", "second real pickup after lost drug")
		else: s.end_trip()

func capacity_and_migration() -> void:
	var s = fresh()
	fill(s)
	check("待领取" in R.finish_meeting(s) and R.issue_pending(s) and "待领取" in todo(s), "pending")
	s = save_read(s, "pending")
	move(s, "aaa", "locker")
	R.reissue(s)
	R.reissue(s)
	check(s.supply_count(CERT) == 1, "reissue once")
	start(s)
	check(not s.pick_up_ground(0) and s.ground_kind(0) == R.DRUG and not s.collected.has(SRC), "failed full-bag take")
	s.end_trip()
	s = fresh()
	while s.add_supply("aaa", "bag"): pass
	R.finish_meeting(s)
	check(R.locate(s, CERT).container == "pocket", "pocket fallback")
	var legacy = fresh()
	legacy.mark_story("meeting")
	var copy = save_read(legacy, "legacy")
	check(R.issue_pending(copy) and copy.supply_count(CERT) == 0, "no auto issue on load")
	R.reissue(copy)
	check(copy.supply_count(CERT) == 1 and fresh().supply_count(CERT) == 0, "old game and fresh isolated")
	var prior := State.new()
	check(prior.load_cabin(folder.path_join("held.json"), Rail.STATIONS.keys()) and R.held_at(prior) == FS and R.record(copy).is_empty(), "independent slots")
	var bad: Dictionary = copy.save_data().duplicate(true)
	bad.content_flags[R.PREFIX + R.DRUG] = {"station":"", "source":SRC}
	check(not State.new().load_data(bad, Rail.STATIONS.keys()), "reject contradictory clearance")

func rescue_dialogue() -> void:
	for target in ["bag", "pocket"]:
		var home = load("res://scenes/game/home.tscn").instantiate()
		home.set_meta("content_preview", true)
		root.add_child(home)
		if home.screen == "rules": home.dismiss_rules()
		await process_frame
		var s = home.state
		s.mark_story("independent")
		s.mark_story("resident")
		s.account = 4000
		home.story.start()
		start(s)
		take(s, target)
		s.trip_deadline_ms = 0
		check(home.check_trip_timeout(), "rescue via timer")
		for i in 3: await process_frame
		check(home.story.active_id == "F06", "rescue before inspection")
		home.story.skip_portrait_lines()
		for i in 3: await process_frame
		if target=="bag":
			check(home.story.active_id.is_empty() and R.available(s, R.DRUG), "lost medicine gives no inspection")
		else:
			check(home.story.active_id=="K01" and R.held_at(s)==JP, "surviving box queued after rescue")
			home.story.skip_portrait_lines()
			check(home.story.active_id=="K01-A", "inspection as of rescue")
		home.queue_free()
		await process_frame

func station_services() -> void:
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	await process_frame
	var s = home.state
	s.story.enabled = true
	s.mark_story("independent")
	s.account = 4000
	start(s)
	take(s)
	home.return_to_cabin()
	check(R.held_at(s) == JP and home.screen == "cabin", "fallback return also checks once")
	s.station = FS
	s.mark_story("meeting")
	fill(s)
	home.use_hotspot("trade")
	var buttons = home.view._demand_list.find_children("*", "Button", true, false)
	check(not buttons.is_empty() and buttons.front().text == "领取药品回收凭证", "visible pending button")
	buttons.front().pressed.emit()
	check("待领取" in home.view._last_status and s.supply_count(CERT) == 0, "still full")
	move(s,"aaa","locker")
	home.view._demand_list.find_children("*", "Button", true, false).front().pressed.emit()
	check(s.supply_count(CERT) == 1 and JP in todo(s), "issue from station service")
	home.show_cabin()
	s.station = JP
	home.use_hotspot("trade")
	home.view._demand_list.find_children("*", "Button", true, false).front().pressed.emit()
	await process_frame
	check(R.released(s), "actual full-bag station service")
	home.show_cabin()
	start(s, false)
	s.trip_deadline_ms = 0
	check(home.check_trip_timeout() and home.screen == "cabin" and R.issue_pending(s) and R.record(s).is_empty(), "rescue via Home reopens lost release")
	home.queue_free()
	await process_frame

func run() -> void:
	folder = OS.get_user_data_dir().path_join("medicine-test-" + str(Time.get_ticks_usec()))
	ordered_route()
	early_route()
	forgotten()
	discard()
	timeout()
	capacity_and_migration()
	await station_services()
	await rescue_dialogue()
	print("MEDICINE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
