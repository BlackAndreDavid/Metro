extends SceneTree
const State=preload("res://scripts/cabin_state.gd")
var failures:=0
var checks:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:call_deferred("run")
func run()->void:
	var session=root.get_node("GameSession")
	session.save_directory=OS.get_environment("METRO_TEST_RESULTS").path_join("save-management-%d-%d" % [int(Time.get_unix_time_from_system()),Time.get_ticks_usec()])
	check(session.create_slot(1,"待修复基地")==OK,"create isolated save")
	check(session.slot_info(1).get("station") == "四平路","a fresh slot starts at Siping Road")
	var path:String=session.slot_path(1);var state:=State.new();var raw:Dictionary=state.save_data().duplicate(true)
	check(FileAccess.file_exists(path + ".summary.json") and session.slot_summary(1).name == "待修复基地",
		"slot picker can read the saved summary")
	check(session.create_slot(2, "第二栏位") == OK and session.create_slot(3, "第三栏位") == OK, "all three slots remain available")
	var legacy_path: String = session.slot_path(2)
	DirAccess.remove_absolute(legacy_path + ".summary.json")
	check(session.slot_summary(2).name == "第二栏位" and FileAccess.file_exists(legacy_path + ".summary.json"),
		"old saves without a sidecar rebuild a display-only summary")
	var broken_path: String = session.slot_path(3)
	var broken := FileAccess.open(broken_path, FileAccess.WRITE)
	broken.store_string("broken")
	broken.close()
	check(session.slot_summary(3).get("invalid", false), "a stale summary cannot disguise malformed JSON")
	raw.bag[1].x=raw.bag[0].x;raw.bag[1].y=raw.bag[0].y
	state.write_save(path,raw);var original:=FileAccess.get_file_as_string(path)
	check(session.slot_info(1).get("invalid",false),"changed geometry overlap remains rejected by normal loading")
	var screen=load("res://scenes/ui/save_select.tscn").instantiate();root.add_child(screen)
	check(FileAccess.get_file_as_string(path)==original,"opening the save selector does not rewrite an invalid save")
	check(screen.find_child("LoadBtn_1", true, false) != null, "the summary can describe a slot with invalid inventory")
	screen.load_slot(1)
	check(screen.message.text.contains("暂时无法读取"), "clicking read still performs strict validation")
	var result:Dictionary=session.repair_slot(1)
	check(result.get("ok",false),"explicit repair repacks conflicting items")
	check(FileAccess.get_file_as_string(result.get("backup",""))==original,"repair backup preserves the exact original bytes")
	var loaded:=State.new();check(loaded.load_cabin(path,session.Rail.STATIONS.keys()),"repaired save loads through strict validation")
	check(session.select_slot(1), "selecting a repaired slot prepares the validated state")
	var selected: State = session._selected_state
	var home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	check(home.state == selected and session.take_selected_state(path) == null,
		"Home consumes the exact validated state once")
	home.queue_free()
	await process_frame
	check(loaded.inventory.size()+loaded.locker.size()==raw.bag.size()+raw.locker.size() and loaded.account==raw.account,"repair preserves item count and funds")
	var legacy:=loaded.save_data().duplicate(true)
	legacy.version=20
	legacy.station="邮电新村"
	legacy.customer_visits={"old_station":{"active":{"visitor":17}}}
	legacy.daily_customer_ids={"old_station":[17]}
	legacy.furniture_layout={"retired_fixture":{"car":0,"x":0,"y":0}}
	legacy.furniture_storage={"retired_fixture":[{"kind":"water","x":0,"y":0,"rotated":false}]}
	var migrated:=State.new()
	check(migrated.load_data(legacy,session.Rail.STATIONS.keys()) and migrated.preparation.any(func(entry): return entry.kind=="water"),
		"v20 cargo in retired storage migrates into fixed storage")
	check(migrated.station=="四平路","legacy save at a closed station returns to Siping Road")
	for location in ["四川北路", "邮电新村", "五角场"]:
		var saved := loaded.save_data().duplicate(true)
		saved.station = location
		saved.charger_used = {"邮电新村": 10}
		var restored := State.new()
		check(restored.load_data(saved, session.Rail.STATIONS.keys()) and restored.station == ("五角场" if location == "五角场" else "四平路")
			and restored.account == loaded.account and restored.day == loaded.day and restored.car_power == loaded.car_power
			and restored.inventory == loaded.inventory and restored.story == loaded.story and saved.station == location,
			"relocate only closed stops without rewriting the input save or losing cargo: " + location)
	var clean := migrated.save_data()
	check(not clean.has("customer_visits") and not clean.has("daily_customer_ids")
		and not clean.has("furniture_storage") and not clean.has("furniture_layout"),
		"new saves contain no customer orders or configurable furniture")
	var reloaded := State.new()
	check(reloaded.load_data(clean,session.Rail.STATIONS.keys()) and reloaded.supply_count("water")==loaded.supply_count("water")+1,
		"reloading migrated cargo preserves the item exactly once")
	var crowded := legacy.duplicate(true)
	for target in ["preparation","locker","bag"]:
		var bounds := loaded.grid_size(target)
		crowded[target].clear()
		for y in bounds.y:
			for x in bounds.x:
				crowded[target].append({"kind":"bolts","x":x,"y":y,"rotated":false})
		var fallback := State.new()
		var fits := fallback.load_data(crowded,session.Rail.STATIONS.keys())
		if target == "bag":
			check(not fits, "migration rejects a full save instead of discarding cargo")
		else:
			var destination := "locker" if target == "preparation" else "bag"
			check(fits and fallback.entries(destination).size()==crowded[destination].size()+1
				and fallback.entries(destination).back().kind=="water", "legacy cargo falls back to "+destination)
	var missing:Dictionary=raw.duplicate(true);missing.bag[0].kind="missing_definition";state.write_save(path,missing);original=FileAccess.get_file_as_string(path)
	check(session.repair_slot(1).has("error") and FileAccess.get_file_as_string(path)==original,"unknown items stop repair without replacement or overwrite")
	var full:Dictionary=raw.duplicate(true);full.bag=[]
	for i in range(200):full.bag.append({"kind":"water","x":0,"y":0,"rotated":false})
	state.write_save(path,full);original=FileAccess.get_file_as_string(path)
	check(session.repair_slot(1).has("error") and FileAccess.get_file_as_string(path)==original,"insufficient space stops without dropping goods")
	var invalid:Dictionary=raw.duplicate(true);invalid.account=-100;state.write_save(path,invalid);original=FileAccess.get_file_as_string(path)
	check(session.repair_slot(1).has("error") and FileAccess.get_file_as_string(path)==original,"repair does not bypass core finance validation")
	state.write_save(path,loaded.save_data());screen.refresh_rows();session.select_slot(1)
	screen.find_child("DelBtn_1",true,false).pressed.emit()
	check(FileAccess.file_exists(path) and screen.has_node("DeleteSaveConfirmation"),"delete button opens confirmation and retains the file")
	screen.get_node("DeleteSaveConfirmation").canceled.emit();await process_frame
	check(FileAccess.file_exists(path),"cancel leaves save intact")
	screen.find_child("DelBtn_1",true,false).pressed.emit();screen.get_node("DeleteSaveConfirmation").confirmed.emit();await process_frame
	check(not FileAccess.file_exists(path) and session.active_save_path.is_empty(),"confirm deletes only the selected slot and clears its active path")
	check(not FileAccess.file_exists(path + ".summary.json"), "deleting a slot discards its display cache")
	check(DirAccess.get_files_at(session.save_directory.path_join("deleted")).size()==1,"deleted save is recoverable from the local deleted directory")
	check(session.delete_slot(0)==ERR_INVALID_PARAMETER and session.delete_save("user://unrelated.json")==ERR_INVALID_PARAMETER,"deletion is limited to configured save slots")
	check(session.create_slot(1,"新基地")==OK,"deleted slot can be reused")
	state.ItemCatalog.aliases["battery_alias"]="aaa";state.ITEM_DEFINITIONS["battery_alias"]=state.ITEM_DEFINITIONS.aaa
	var battery:Array=[{"kind":"battery_alias","x":0,"y":0,"rotated":false,"charge":75}]
	var restored:Dictionary=state.read_cargo(battery,Vector2i.ONE)
	check(not restored.is_empty() and restored.entries[0].kind=="aaa" and restored.entries[0].charge==75,"renamed battery retains charge during save loading")
	battery[0].erase("charge");check(state.read_cargo(battery,Vector2i.ONE).is_empty(),"battery aliases cannot bypass charge validation")
	screen.queue_free();await process_frame
	print("SAVE_MANAGEMENT: %d checks, %d failures" % [checks,failures])
	if failures==0:print("SAVE_MANAGEMENT_OK")
	quit(0 if failures==0 else 1)
