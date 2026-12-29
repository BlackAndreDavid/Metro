extends SceneTree
## Round-trip only a packed copy in user://. Do not write to the authored scenes.
const Bridge = preload("res://scripts/exploration/street_editor_bridge.gd")
const Lobby = preload("res://scenes/exploration/authored/street_xh_lobby.tscn")
const TARGET := "Middle/地库/Middle"
const BOX := TARGET + "/xh_b1_med_01"
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(msg)

func run() -> void:
	var editor = Bridge.new()
	var room = Lobby.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var original = editor.field_values(room.get_node(BOX))
	check(original.refresh_policy == 3 and original.once_condition == 1 and original.spawn_chance == 1 and original.stable_id == "xh_b1_med_01", "B1 editor defaults")
	for entry in [["spawn_chance", -0.01],["spawn_chance",1.1],["once_condition",4],["refresh_policy",0.5]]:
		var error: String = editor.apply_changes(room,[{"op":"set","path":BOX,"field":entry[0],"value":entry[1]}])
		check(error.contains(BOX), "invalid " + entry[0])
	for wrong in [{"stable_id":"xh_b1_med_01"}, {"refresh_policy":3, "once_condition":2},
			{"item_kind":"med_recovery_permit"}, {"item_kind":"clobazam_tablets","refresh_policy":3,"once_condition":1}]:
		var bad = Lobby.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		var fields := {"position":[2020,375], "item_kind":"aaa","refresh_policy":1}
		fields.merge(wrong, true)
		var problem: String = editor.apply_changes(bad,[{"op":"add","path":TARGET,"piece":"pickup","name":"无效点","fields":fields}])
		check(not problem.is_empty() and "无效点" in problem, "reject and locate " + str(wrong))
		bad.free()
	var changes := []
	for i in 2:
		changes.append({"op":"add","piece":"pickup","name":"复制点" + str(i),"path":TARGET,
			"fields":{"position":[250+i*80,375], "item_kind":"aaa", "refresh_policy":3, "stable_id":"",
			"once_condition":2,"required_flag":"open", "completion_flag":"done/test", "spawn_chance":0.4}})
	changes.append({"op":"add","piece":"cabinet","name":"测试柜","path":TARGET,
		"fields":{"position":[500,375],"refresh_policy":2,"loot_rolls":3,"loot_weights":{"aaa":1.0}, "spawn_chance":0.4}})
	var problem: String = editor.apply_changes(room,changes)
	check(problem.is_empty(), "accept independent sources " + problem)
	var path := "user://refresh-copy-%s.tscn" % Time.get_ticks_usec()
	var packed := PackedScene.new()
	check(packed.pack(room) == OK and ResourceSaver.save(packed, path) == OK, "pack edited lobby")
	room.free()
	var copy = ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	var p = copy.get_node(TARGET + "/复制点0")
	var q = copy.get_node(TARGET + "/复制点1")
	var cab = copy.get_node(TARGET + "/测试柜")
	check(not p.stable_id.is_empty() and p.stable_id != q.stable_id and q.stable_id != cab.stable_id, "generated independent IDs")
	check(p.refresh_policy == 3 and p.once_condition == 2 and p.required_flag == "open" and p.completion_flag == "done/test" and is_equal_approx(p.spawn_chance,0.4), "reopen pickup")
	check(cab.loot_rolls == 3 and cab.loot_weights["aaa"] == 1 and cab.refresh_policy == 2 and is_equal_approx(cab.spawn_chance,0.4), "reopen cabinet")
	check(editor.field_values(copy.get_node(BOX)) == original, "B1 unchanged")
	copy.free()
	editor.free()
	print("LOOT EDITOR: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
