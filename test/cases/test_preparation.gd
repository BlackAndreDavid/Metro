extends SceneTree
const State=preload("res://scripts/cabin_state.gd")
const Rail=preload("res://scripts/cabin_map.gd")
const Repair=preload("res://scripts/core/save_repair.gd")
var failures:=0
var checks:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:call_deferred("run")
func mouse(at: Vector2,down: bool)->void:
	var event:=InputEventMouseButton.new();event.position=at;event.global_position=at;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down;root.push_input(event,true)
func motion(at: Vector2,previous: Vector2)->void:
	var event:=InputEventMouseMotion.new();event.position=at;event.global_position=at;event.relative=at-previous;event.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(event,true)
func drag(start: Vector2,destination: Vector2)->void:
	mouse(start,true);motion(start+Vector2(18,0),start);await process_frame
	motion(destination,start+Vector2(18,0));await process_frame
	check(root.gui_is_dragging(),"native drag starts through actual controls")
	mouse(destination,false);await process_frame
func cargo_grid(home: Control,container: String)->Control:
	for grid in home.grids:
		if grid.container==container:return grid
	return null
func cargo_point(grid: Control,entry: Dictionary)->Vector2:
	return grid.global_position+(Vector2(entry.x,entry.y)+Vector2(.5,.5))*grid.cell_size
func check_tool_slots()->void:
	var s:=State.new()
	check(s.add_supply("wrench","locker"),"stock a wrench for tool slot tests")
	var tool:Dictionary=s.locker.filter(func(e):return e.kind=="wrench")[0]
	var lamp:Dictionary=s.locker.filter(func(e):return e.kind=="flashlight")[0]
	var w:={"source":"locker","id":tool.id,"rotated":false}
	var f:={"source":"locker","id":lamp.id,"rotated":false}
	check(s.footprint("wrench")==Vector2i(1,3) and s.footprint("flashlight")==Vector2i.ONE,"tool footprints")
	check(not s.place(w,"pocket",Vector2i.ZERO) and not s.place(f,"pocket",Vector2i(1,0)),"sockets reject each other's tools")
	check(not s.can_place({"source":"bag","id":s.inventory[0].id},"pocket",Vector2i(3,0)),"loose cargo cannot steal a socket")
	check(s.add_supply("water","pocket") and s.entry_at("pocket",Vector2i(4,0)).kind=="water","two spare cells still accept cargo")
	s.auto_repair_level=3
	s.depart({"heavy":false,"crowbar":false,"wrench":true},0)
	s.gear.wrench_equipped=true
	check(not s.salvage_vehicle_part("test","bolts").is_empty() and not s.vehicle_part_taken("test","bolts"),"locker wrench and stale gear flags never unlock salvage")
	s.end_trip()
	s.auto_repair_level=0
	check(s.auto_place(w,"bag").is_empty(),"take physical wrench")
	s.depart({"heavy":false,"inventory_tools":true},0)
	check(not s.salvage_vehicle_part("test","bolts").is_empty(),"wrench does not bypass training")
	s.auto_repair_level=1
	check(s.salvage_vehicle_part("test","bolts").is_empty() and s.supply_count("bolts")==1,"trained player can use a wrench in bag")
	check(s.salvage_vehicle_part("test","bolts").is_empty() and s.vehicle_remaining("test","bolts")==8 and not s.salvage_vehicle_part("test","engine").is_empty(),"second bolt available while advanced parts remain locked")
	check(s.equip_wrench().is_empty() and s.item_rect(s.find_entry("pocket",tool.id))==Rect2i(1,0,3,1),"shortcut equips horizontally")
	check(s.salvage_vehicle_part("test","tire").is_empty(),"slotted wrench permits trained salvage")
	s.end_trip()
	var old:=State.new().save_data().duplicate(true)
	old.version=22
	old.pocket=[{"kind":"flashlight","x":4,"y":0,"rotated":true,"cell_charge":37},{"kind":"wrench","x":2,"y":0,"rotated":true},{"kind":"water","x":0,"y":0,"rotated":true}]
	old.locker=[{"kind":"steel_plate","x":9,"y":1,"rotated":false},{"kind":"aaa","x":8,"y":1,"rotated":false,"charge":88}]
	old.preparation=[{"kind":"large_backpack","x":0,"y":0,"rotated":false},{"kind":"wrench","x":0,"y":2,"rotated":false}]
	check(s.load_data(old,Rail.STATIONS.keys()),"old adjacent footprints migrate")
	check(s.installed_charge==37 and s.equipped_flashlight().x==0 and s.entry_at("pocket",Vector2i(3,0)).get("kind")=="wrench","lamp charge and new slots survive migration")
	check(s.supply_count("wrench")==2 and s.supply_count("steel_plate")==1 and s.supply_count("large_backpack")==1 and s.supply_count("water")==2,"no old tools, cargo or packs lost")
	check(s.load_data(s.save_data().duplicate(true),Rail.STATIONS.keys()) and s.installed_charge==37 and s.supply_count("wrench")==2,"repeated load is stable")
	old.pocket=[]
	old.active_item={"kind":"wrench","x":0,"y":0,"rotated":false}
	check(s.load_data(old,Rail.STATIONS.keys()) and s.active_item.is_empty() and s.has_wrench(),"legacy active wrench moves to its socket")
	old.active_item={"kind":"large_backpack","x":0,"y":0,"rotated":false}
	check(s.load_data(old,Rail.STATIONS.keys()) and s.active_item.is_empty() and s.supply_count("large_backpack")==2,"oversize old active backpack moves to storage")
	check(s.load_data(s.save_data().duplicate(true),Rail.STATIONS.keys()) and s.supply_count("large_backpack")==2,"migrated active backpack survives a second load")

func check_rental_and_cells() -> void:
	var s := State.new()
	var suit := {"heavy":true, "inventory_tools":true}
	s.account = 199
	var before := s.save_data().duplicate(true)
	check(not s.depart(suit, 1).is_empty() and before == s.save_data(), "deposit cannot be borrowed and failed departure preserves cargo")
	s.account = 200
	s.debt = 0
	check(s.depart(suit, 1).is_empty() and s.account == 0 and s.debt == 50, "only rent may use credit")
	s.end_trip()
	s.end_trip()
	check(s.account == 200 and s.debt == 50, "normal exit refunds exactly one deposit")
	check(s.depart(suit, 1).is_empty() and s.fail_trip() == 200 and s.account == 0 and s.debt == 100, "timeout keeps deposit only")
	s = State.new()
	s.account = 100
	check(s.depart({"heavy":false,"inventory_tools":true}, 1).is_empty() and s.fail_trip() == 0 and s.account == 70 and s.debt == 0, "ordinary suit only costs rent on timeout")
	s = State.new()
	check(s.supply_count("computer") == 0, "no duplicate terminal in new locker")
	s.add_supply("computer","locker")
	var restore := State.new()
	check(restore.load_data(s.save_data(), Rail.STATIONS.keys()) and restore.supply_count("computer") == 0, "remove duplicate terminal from saved cargo")
	s.car_power = 3
	s.add_supply("aaa","locker")
	var cell: Dictionary = s.locker.filter(func(e): return e.kind == "aaa")[0]
	cell.charge = 0
	check(s.recharge_battery(cell.id).is_empty() and cell.charge == 100 and s.car_power == 1, "empty locker cell charges for two")
	var lamp: Dictionary = s.locker.filter(func(e): return e.kind == "flashlight")[0]
	lamp.cell_charge = 50
	check(s.recharge_battery(lamp.id).is_empty() and lamp.cell_charge == 100 and s.car_power == 0, "stored flashlight charges its own cell")
	cell.charge = 25
	check(not s.recharge_battery(cell.id).is_empty() and cell.charge == 25 and s.car_power == 0, "failed recharge preserves both balances")

func run()->void:
	check_rental_and_cells()
	check_tool_slots()
	var state:=State.new()
	check(state.grid_size("preparation")==State.PREPARATION and state.preparation.size()==2 and state.supply_count("flashlight")==1 and state.supply_count("wrench")==0,"starter lamp only, no free wrench")
	var lamp: Dictionary = state.locker.filter(func(e):return e.kind=="flashlight")[0]
	var aaa: Dictionary = state.entry_at("bag",Vector2i.ZERO)
	check(state.installed_charge == state.NO_CELL and not state.carried_tools().light,"new lamp has no installed battery")
	check(state.auto_place({"source":"locker","id":lamp.id},"bag").is_empty() and not state.carried_tools().light,"bag alone does not enable the lamp")
	check(not state.place({"source":"bag","id":aaa.id,"rotated":false},"battery",Vector2i.ZERO),"no installation without equipped lamp")
	check(state.place({"source":"bag","id":lamp.id,"rotated":false},"pocket",Vector2i.ZERO) and state.equipped_flashlight().id == lamp.id,"lamp goes in first socket")
	check(state.depart({"heavy":false,"inventory_tools":true},0).is_empty() and state.gear.light and not state.gear.crowbar,"loadout uses equipped lamp")
	check(not state.toggle_flashlight().is_empty() and not state.flashlight_on,"empty lamp stays off")
	check(state.place({"source":"bag","id":aaa.id,"rotated":false},"battery",Vector2i.ZERO) and state.find_entry("bag",aaa.id).is_empty(),"install consumes exactly one loose battery")
	check(state.toggle_flashlight().is_empty() and state.flashlight_on,"physical charged battery enables lamp")
	state.tick_flashlight(1.0)
	var remaining: int = state.installed_charge
	check(remaining > 0 and remaining < 100, "light drains its installed cell")
	check(state.auto_place({"source":"pocket","id":lamp.id},"bag").is_empty() and not state.flashlight_on and state.installed_charge == state.NO_CELL, "unequipping interrupts light")
	check(state.auto_place({"source":"bag","id":lamp.id},"pocket").is_empty() and state.installed_charge == remaining,"re-equipped lamp keeps its charge")
	var loaded_lamp := State.new()
	check(loaded_lamp.load_data(state.save_data().duplicate(true),Rail.STATIONS.keys()) and loaded_lamp.installed_charge == remaining,"per-lamp charge and position survive save")
	loaded_lamp.add_supply("aaa","locker")
	var spare: Dictionary = loaded_lamp.locker.filter(func(e):return e.kind=="aaa")[0]
	check(loaded_lamp.place({"source":"locker","id":spare.id,"rotated":false},"battery",Vector2i.ZERO) and spare.charge == remaining and loaded_lamp.installed_charge==100,"swap returns old cell to the exact source position")
	check(loaded_lamp.place({"source":"battery","id":State.NO_CELL,"rotated":false},"locker",Vector2i(5,2)) and loaded_lamp.installed_charge==State.NO_CELL and loaded_lamp.entry_at("locker",Vector2i(5,2)).charge==100,"removing battery into locker is lossless")
	var old := State.new().save_data().duplicate(true)
	old.version = 21
	old.installed_charge = 46
	var old_lamp: Dictionary = old.locker.filter(func(e):return e.kind=="flashlight")[0]
	old.locker.erase(old_lamp)
	old_lamp.x=0
	old_lamp.y=4
	old.preparation.append(old_lamp)
	check(loaded_lamp.load_data(old,Rail.STATIONS.keys()) and loaded_lamp.locker.any(func(e):return e.kind=="flashlight") and loaded_lamp.locker.any(func(e):return e.kind=="aaa" and e.charge==46),"v21 preparation lamp and separate charge are accessible in the locker")
	check(loaded_lamp.load_data(loaded_lamp.save_data().duplicate(true),Rail.STATIONS.keys()) and loaded_lamp.supply_count("aaa")==2 and loaded_lamp.supply_count("flashlight")==1,"no duplication after migration")
	var warehouse: Array=state.preparation.duplicate(true)
	check(not state.place({"source":"preparation","id":warehouse[0].id,"rotated":false},"bag",Vector2i.ZERO),"base warehouse inaccessible while exploring")
	state.fail_trip()
	check(state.preparation==warehouse and state.pocket.is_empty(),"timeout loses carried tools but preserves stored tools")
	state=State.new();state.inventory.clear()
	var pack:Dictionary=state.preparation.filter(func(e):return e.kind=="large_backpack")[0]
	check(state.place({"source":"preparation","id":pack.id,"rotated":false},"backpack",Vector2i.ZERO) and state.bag_size()==Vector2i(6,5),"equipped large backpack expands storage")
	state.inventory.append(state.make_entry("bolts",Vector2i(5,4),false))
	var before:=state.save_data().duplicate(true)
	check(not state.auto_place({"source":"backpack","id":pack.id,"rotated":false},"preparation").is_empty() and state.save_data()==before,"cannot unload a backpack containing cargo")
	state.inventory.clear()
	var small:Dictionary=state.preparation.filter(func(e):return e.kind=="small_backpack")[0]
	check(state.place({"source":"preparation","id":small.id,"rotated":false},"backpack",Vector2i.ZERO) and state.bag_size()==Vector2i(5,4),"equipping small backpack restores its storage capacity")
	var identities: Array=state.preparation.map(func(e):return e.id)
	check(state.sort_container("preparation").is_empty() and state.preparation.all(func(e):return e.id in identities),"sorting warehouse preserves item identities")
	var materials:=State.new()
	for kind in materials.EXPANSION_COST:
		for n in range(materials.EXPANSION_COST[kind]):materials.add_supply(kind,"preparation")
	check(materials.expand_carriage().is_empty() and materials.material_count("steel_plate")==0 and materials.material_count("bolts")==0 and materials.material_count("tools")==0,"expansion consumes warehouse materials exactly once")
	var legacy:=State.new();legacy.wide_bag=true;legacy.inventory.append(legacy.make_entry("bolts",Vector2i(5,4),false));legacy.sync_carried_tools()
	check(legacy.bag_size()==Vector2i(5,4) and legacy.depart({"heavy":false,"inventory_tools":true},0).is_empty(),"departure reflows legacy out-of-bounds positions into the equipped backpack")
	var saved:=state.save_data().duplicate(true)
	var loaded:=State.new()
	check(loaded.load_data(saved,Rail.STATIONS.keys()) and loaded.preparation.size()==2,"warehouse persists across saves")
	saved.version=16;saved.erase("preparation")
	check(loaded.load_data(saved,Rail.STATIONS.keys()) and loaded.preparation.size()==2,"v16 migrates existing cargo plus new starter warehouse")
	check(loaded.depart({"heavy":false,"inventory_tools":true},0).is_empty() and not loaded.gear.light,"may deliberately depart without a flashlight")
	check(not loaded.toggle_flashlight().is_empty(),"missing physical flashlight cannot light")
	loaded.end_trip();saved=loaded.save_data().duplicate(true)
	saved.preparation[0].x=100
	var fixed:=Repair.repair(saved,Rail.STATIONS.keys())
	check(not fixed.has("error") and loaded.load_data(fixed.data,Rail.STATIONS.keys()) and loaded.preparation.size()==2,"save repair preserves and repacks preparation storage")
	# This fixture exercises the legacy preparation warehouse and equipment slots.
	# test_cabin_transfer covers the PSD page with the shared locker.
	var home=load("res://scenes/game/home.tscn").instantiate()
	home.use_authored_cabin = false
	root.add_child(home);await process_frame
	check(home.state.add_supply("wrench","locker"),"stock a wrench for legacy drag and drop")
	var stored:Dictionary=home.state.locker.filter(func(e):return e.kind=="wrench")[0]
	home.state.auto_place({"source":"locker","id":stored.id},"preparation")
	home.show_cabin();home.use_hotspot("gear");await process_frame
	check(home.screen=="gear", "only the door action opens departure")
	home.view.set_bag_open(true);await process_frame
	var targets:Array=[]
	for grid in home.grids:targets.append(grid.container)
	check("preparation" in targets and "bag" in targets and "battery" in targets and not home.battery_panel.visible and is_instance_valid(home.view.equipment.active),"battery slot is hidden until the lamp opens")
	var bag: Control
	for grid in home.grids:
		if grid.container=="bag":bag=grid
	var tool:Dictionary=home.state.preparation.filter(func(e):return e.kind=="wrench")[0]
	var spot:Dictionary=home.state.first_free_placement("wrench","bag")
	home.select_cargo("preparation",tool.id);home.selection.rotated=spot.rotated
	home.pointer_position=bag.get_global_transform_with_canvas()*(Vector2(spot.cell)*bag.cell_size+Vector2(5,5))
	bag._drop_data(Vector2.ZERO,home.selection)
	check(home.screen=="gear" and home.state.carried_tools().wrench and home.selection.is_empty(),"dropping a warehouse tool into bag stays in preparation UI and refreshes capability")
	var page: Control=home.view
	var native_tool: Dictionary=home.state.inventory.filter(func(e):return e.kind=="wrench")[0]
	var target: Dictionary=home.state.first_free_placement("wrench","preparation")
	var prep_grid: Control=cargo_grid(home,"preparation");bag=cargo_grid(home,"bag")
	await drag(cargo_point(bag,native_tool),prep_grid.global_position+(Vector2(target.cell)+Vector2(.5,.5))*prep_grid.cell_size)
	check(home.state.find_entry("preparation",native_tool.id).size()>0 and home.view==page and home.selection.is_empty(),"real bag-to-preparation drag refreshes in place")
	var stored_tool: Dictionary=home.state.find_entry("preparation",native_tool.id)
	target=home.state.first_free_placement("wrench","bag")
	await drag(cargo_point(prep_grid,stored_tool),bag.global_position+(Vector2(target.cell)+Vector2(.5,.5))*bag.cell_size)
	check(home.state.carried_tools().wrench and home.view==page and home.selection.is_empty(),"real preparation-to-bag drag refreshes in place")
	native_tool=home.state.find_entry("bag",native_tool.id)
	var socket:Vector2=home.view.equipment.pocket.global_position+Vector2(2.5,.5)*home.view.CELL_PIXELS
	await drag(cargo_point(bag,native_tool),socket)
	check(home.state.find_entry("pocket",native_tool.id).size()>0 and home.state.carried_tools().wrench and home.state.find_entry("bag",native_tool.id).is_empty(),"equipment drag keeps a wrench carried outside inventory space")
	await drag(socket-Vector2(home.view.CELL_PIXELS,0),prep_grid.global_position+Vector2(4.5,2.5)*prep_grid.cell_size)
	check(home.state.pocket.is_empty() and not home.state.carried_tools().wrench and home.state.find_entry("preparation",native_tool.id).size()>0,"equipment can be dragged back to preparation storage")
	stored_tool=home.state.find_entry("preparation",native_tool.id)
	await drag(cargo_point(prep_grid,stored_tool),socket)
	check(home.state.find_entry("pocket",native_tool.id).size()>0 and home.state.find_entry("preparation",native_tool.id).is_empty(),"equipment accepts direct warehouse-to-slot dragging")
	var before_pixels: PackedByteArray
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		before_pixels=root.get_texture().get_image().get_region(Rect2i(Vector2i(bag.global_position),Vector2i(44,44))).get_data()
	var swapping:=State.new();var wide_tool: Dictionary=swapping.preparation.filter(func(e):return e.kind=="large_backpack")[0]
	check(swapping.place({"source":"preparation","id":wide_tool.id,"rotated":false},"backpack",Vector2i.ZERO) and swapping.bag_size()==Vector2i(6,5),"equipped backpack expands capacity")
	swapping.inventory.clear()
	for y in range(5):
		for x in range(6):swapping.inventory.append(swapping.make_entry("bolts",Vector2i(x,y),false))
	var outgoing:Dictionary=swapping.preparation.filter(func(e):return e.kind=="small_backpack")[0];var swap_before:Dictionary=swapping.save_data().duplicate(true)
	check(not swapping.place({"source":"preparation","id":outgoing.id,"rotated":false},"backpack",Vector2i.ZERO) and swapping.save_data()==swap_before,"equipment swap that would clip cargo is atomic")
	if DisplayServer.get_name()!="headless" and not OS.get_environment("METRO_TEST_RESULTS").is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(OS.get_environment("METRO_TEST_RESULTS"))
		check(root.get_texture().get_image().get_region(Rect2i(Vector2i(bag.global_position),Vector2i(44,44))).get_data()==before_pixels,"persistent inventory textures survive a catalogue refresh")
		root.get_texture().get_image().save_png(OS.get_environment("METRO_TEST_RESULTS").path_join("departure-equipment.png"))
	home.queue_free();await process_frame
	print("PREPARATION_OK: %d checks, %d failures" % [checks,failures]);quit(1 if failures else 0)
