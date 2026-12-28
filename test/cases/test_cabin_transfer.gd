extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)

func tick() -> void:
	await process_frame
	await process_frame

func mouse_button(at: Vector2, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.shift_pressed = shift
	event.position = at
	event.global_position = at
	root.push_input(event, true)

func motion(at: Vector2, delta: Vector2, down: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.position = at
	event.global_position = at
	event.relative = delta
	root.push_input(event, true)

func click(at: Vector2, shift := false) -> void:
	motion(at, Vector2.ZERO, false)
	mouse_button(at, true, shift)
	mouse_button(at, false, shift)
	await tick()

func drag(start: Vector2, finish: Vector2) -> void:
	motion(start, Vector2.ZERO, false)
	mouse_button(start, true)
	await process_frame
	var last := start
	for i in range(1, 9):
		var at := start.lerp(finish, i / 8.0)
		motion(at, at - last, true)
		last = at
		await process_frame
	mouse_button(finish, false)
	await tick()

func center(grid: Control, x: int, y: int) -> Vector2:
	return (grid.get_global_rect().position + (Vector2(x,y) + Vector2(0.5,0.5)) * grid.cell_size - grid.get_scroll_offset()) / 3.0

func capture(label: String) -> void:
	var folder := OS.get_environment("METRO_CAPTURE_DIR")
	if folder.is_empty(): return
	await create_timer(0.32).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))

func hold_drag(start: Vector2, finish: Vector2) -> void:
	motion(start, Vector2.ZERO, false)
	mouse_button(start, true)
	await tick()
	motion(start.lerp(finish, 0.5), (finish-start) * 0.5, true)
	await tick()
	motion(finish, (finish-start) * 0.5, true)
	await tick()

func check_drag_preview(home: Control, bag: Control, locker: Control) -> void:
	var state = home.state
	var battery: Dictionary = state.entry_at("bag", Vector2i.ZERO)
	if battery.is_empty(): return
	var to := center(locker, 4, 1)
	await hold_drag(center(bag, 0, 0), to)
	check(locker._target.visible and locker._target_valid and locker._target_cells == [Vector2i(4,1)], "single-cell valid target")
	check(not home.active_overlay_ui._hover_cap.visible and not bag._sel_box.visible, "drag hides hover overlay")
	var ghost = root.find_child("CarriedItem", true, false)
	var source = bag._items_layer.get_node("Bag_" + str(battery.id)).get_child(1)
	check(ghost != null and ghost.get_child(0).size == source.size and not source.visible, "one original-size sprite")
	await capture("drag-battery")
	var blocked := center(locker, 0, 0)
	motion(blocked, blocked - to, true)
	await tick()
	check(locker._target.visible and not locker._target_valid, "occupied target marked invalid")
	await capture("drag-blocked")
	mouse_button(blocked, false)
	await tick()
	check(source.visible and not locker._target.visible and state.entry_at("bag", Vector2i.ZERO).get("id") == battery.id, "rejected drop restores sprite and inventory")

	var bottle: Dictionary = state.inventory.filter(func(e): return e.kind == "water")[0]
	var from_cell := Vector2i(bottle.x, bottle.y)
	var start := center(bag, bottle.x, bottle.y + 1)
	to = center(locker, 5, 3)
	await hold_drag(start, to)
	check(locker._target_valid and locker._target_cells == [Vector2i(5,2),Vector2i(5,3)], "two-cell target preserves bottom grab")
	await capture("drag-bottle")
	mouse_button(to, false)
	await tick()
	check(state.entry_at("locker", Vector2i(5,2)).get("id") == bottle.id, "placed exactly in highlighted cells")
	await drag(to, center(locker,5,4))
	check(state.entry_at("locker",Vector2i(5,3)).get("id") == bottle.id and state.entry_at("locker",Vector2i(5,2)).is_empty(), "same-grid slide can overlap source")
	await drag(center(locker,5,4), center(bag, from_cell.x, from_cell.y+1))
	check(state.entry_at("bag", from_cell).get("id") == bottle.id, "restored two-cell bottle")
	await hold_drag(start, center(bag, 3, 0))
	check(not bag._target_valid and bag._target.visible, "partially outside is invalid")
	mouse_button(center(bag, 3, 0), false)
	await tick()
	check(state.entry_at("bag", from_cell).get("id") == bottle.id and not bag._target.visible, "boundary drop leaves no ghost")

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
	await tick()

func check_backpack_and_cell() -> void:
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var state = home.state
	state.station = "江湾体育场"
	state.account = 1800
	var small_id: int = state.backpack_item.id
	var receipt = state.commit_container_trade(["large_backpack"], [], "locker")
	check(receipt.problem.is_empty() and state.account < 1800, "station sells large pack to locker")
	if not receipt.problem.is_empty():
		home.queue_free()
		return
	var large: Dictionary = state.locker.filter(func(e): return e.kind == "large_backpack")[0]
	state.station = "四平路"
	home.use_hotspot("gear")
	await tick()
	var page = home.gear_page()
	var screen = page.root3840
	var locker = screen.get_node("LockerGrid")
	var bag = screen.get_node("BagGrid")
	var slot = screen.get_node("BackpackPanel/BackpackGrid")
	var gear = screen.get_node("WeaponsGrid")
	var origin := Vector2i(large.x, large.y)
	locker.set_scroll_offset(Vector2(maxi(0, origin.x - 2) * locker.cell_size, 0))
	var target := center(slot, 0, 0)
	check(slot._cells_layer.get_child_count() == 1 and bag.unlocked_cols == 5, "one slot for equipped small bag")
	await drag(center(locker, large.x + 1, large.y + 1), target)
	check(state.backpack_item.id == large.id and state.entry_at("locker", origin).get("id") == small_id, "drag large bag by interior cell and return small one")
	check(bag.grid_rows == 5 and bag.unlocked_cols == 6 and bag.size.y == 5 * bag.cell_size, "all thirty cells visible")
	check(gear._cells_layer.get_child(0).get_rect().end.x < gear._cells_layer.get_child(1).position.x, "blank gutter between lamp and wrench")
	await capture("large-pack")
	await drag(center(locker, origin.x, origin.y), target)
	check(state.backpack_item.id == small_id and bag.grid_rows == 4 and bag.unlocked_cols == 5, "small pack restores original dimensions")
	await drag(center(locker, origin.x, origin.y), target)
	var before: Array = state.inventory.duplicate(true)
	while state.add_supply("aaa", "bag"): pass
	page.refresh_inventory()
	await drag(center(locker, origin.x, origin.y), target)
	check(state.backpack_item.id == large.id and state.used_cells("bag") == 30 and state.find_entry("locker", small_id).size() > 0, "overfull downgrade rejected without loss")
	state.inventory.assign(before)
	var spare = state.make_entry("suit_cell", Vector2i(5,4), false)
	state.inventory.append(spare)
	var second = state.make_entry("suit_cell", Vector2i(4,0), false)
	state.pocket.append(second)
	page.refresh_inventory()
	var gap: Vector2 = (gear.get_global_rect().position + Vector2(1.15, 0.5) * gear.cell_size) / 3.0
	await drag(center(bag, 5, 4), gap)
	check(state.find_entry("bag", spare.id).get("kind") == "suit_cell" and gear._cell_for(Vector2(1.15, 0.5)*gear.cell_size, {"source":"bag","id":spare.id}).x < 0, "tool gap is not a cell")
	home.confirm_departure()
	await create_timer(0.55).timeout
	await key(KEY_B)
	var panel = home.surface_pack
	bag = panel.get_node("BagGrid")
	gear = panel.get_node("Equipment/WeaponsGrid")
	var suit = panel.get_node("Equipment/SuitCellSlot")
	check(state.gear.wide and bag.size == Vector2(6,5) * bag.cell_size, "expedition carries chosen pack")
	check(gear.cell_at(Vector2(1.15, 0.5) * gear.cell_size).x < 0, "same gap on expedition")
	state.trip_deadline_ms = Time.get_ticks_msec() + 25000
	state.enter_trip_shelter()
	var dest: Vector2 = suit.get_global_rect().get_center() / 3.0
	var pos: Vector2 = (bag.get_global_rect().end - Vector2.ONE * bag.cell_size / 2) / 3.0
	await drag((bag.get_global_rect().position + Vector2.ONE * bag.cell_size / 2) / 3.0, dest)
	check(state.sheltered_ms <= 25000 and state.entry_at("bag", Vector2i.ZERO).get("kind") == "aaa", "lamp battery cannot power suit")
	await drag(pos, dest)
	var full: int = state.trip_limit() * 1000
	check(state.sheltered_ms == full and state.entry_at("bag", Vector2i(5,4)).get("kind") == "old_suit_cell", "last row swap refills in shelter and returns old cell in place")
	check(suit.get_node("Installed").visible and gear.items.get_child(0).get_rect().end.x < gear.items.get_child(1).position.x, "installed cell visible and tool gap clear")
	await capture("cell-swap")
	state.sheltered_ms = 30000
	await drag(pos, dest)
	check(state.sheltered_ms == 30000, "old cell cannot be reused")
	state.leave_trip_shelter()
	state.trip_deadline_ms = Time.get_ticks_msec() + 20000
	await key(KEY_B)
	await key(KEY_C)
	check(state.remaining_ms() > full - 3000 and state.entry_at("pocket", Vector2i(4,0)).get("kind") == "old_suit_cell", "C uses same exchange on surface")
	var remaining: int = state.remaining_ms()
	await create_timer(0.08).timeout
	check(state.remaining_ms() < remaining, "surface timer runs after exchange")
	state.end_trip()
	var restored = load("res://scripts/cabin_state.gd").new()
	check(restored.load_data(state.save_data().duplicate(true), state.Rail.STATIONS.keys()) and restored.backpack_item.kind == "large_backpack" and restored.entry_at("bag",Vector2i(5,4)).get("kind") == "old_suit_cell", "save retains backpack and spent cell")
	home.queue_free()
	await tick()

func check_flashlight() -> void:
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview",true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var state = home.state
	state.station = "四平路"
	state.account = 1800
	home.use_hotspot("gear")
	await tick()
	var screen = home.gear_page().root3840
	var locker = screen.get_node("LockerGrid")
	var bag = screen.get_node("BagGrid")
	var gear = screen.get_node("WeaponsGrid")
	var slot = screen.get_node("BatteryPanel/BatteryGrid")
	var lamp: Dictionary = state.locker.filter(func(e):return e.kind=="flashlight")[0]
	var wrench: Dictionary = state.locker.filter(func(e):return e.kind=="wrench")[0]
	var source := center(locker,lamp.x,lamp.y)
	check(screen.get_node("FlashlightKey").text=="1" and screen.get_node("WrenchKey").text=="2","preparation shows both hotkeys")
	check(state.item_cells(lamp).size()==1 and state.item_cells(wrench).size()==3,"square flashlight and three-cell wrench")
	check(not screen.has_node("StoryLight") and not slot.is_visible_in_tree() and state.installed_charge==state.NO_CELL,"no shortcut or default cell")
	await capture("lamp-locker")
	await drag(source,center(gear,0,0))
	check(state.entry_at("pocket",Vector2i.ZERO).get("id")==lamp.id and state.find_entry("locker",lamp.id).is_empty(),"lamp in first socket")
	var card = gear._items_layer.get_node("Pocket_%d" % lamp.id)
	check(card.size == Vector2.ONE*gear.cell_size and is_zero_approx(card.get_child(1).rotation), "upright lamp takes one cell")
	await drag(center(locker,wrench.x,wrench.y+2),center(gear,2,0))
	check(state.entry_at("pocket",Vector2i(1,0)).get("id")==wrench.id and state.entry_at("pocket",Vector2i(3,0)).get("id")==wrench.id,"lower wrench grip snaps to all three cells")
	check(gear._items_layer.get_node("Pocket_%d" % wrench.id).size==Vector2(3,1)*gear.cell_size,"wrench card spans three cells")
	await click(center(gear,0,0))
	check(slot.is_visible_in_tree() and slot.size==Vector2.ONE*slot.cell_size and slot._cells_layer.get_child_count()==1,"clicking lamp opens exactly one cell")
	check(not home.battery_panel.get_node("Frame").get_global_rect().intersects(gear.get_global_rect()),"battery frame clear of preparation row")
	await capture("lamp-empty")
	var water: Dictionary = state.inventory.filter(func(e):return e.kind=="water")[0]
	await drag(center(bag,water.x,water.y),center(slot,0,0))
	check(state.installed_charge==state.NO_CELL and not state.find_entry("bag",water.id).is_empty(),"non-battery rejected")
	await drag(center(bag,0,0),center(slot,0,0))
	check(state.installed_charge==100 and state.supply_count("aaa")==0,"dragging one AAA fills the cell")
	await capture("lamp-loaded")
	await drag(center(slot,0,0),center(locker,4,1))
	check(state.installed_charge==state.NO_CELL and state.entry_at("locker",Vector2i(4,1)).get("charge")==100,"remove battery into locker")
	await drag(center(locker,4,1),center(slot,0,0))
	check(state.installed_charge==100 and state.supply_count("aaa")==0,"load cell directly from locker")
	await click(center(gear,0,0))
	check(not slot.is_visible_in_tree(),"second click hides slot")
	state.auto_repair_level=1
	home.confirm_departure()
	await create_timer(0.55).timeout
	var street = home.surface_block
	street.player_x = street.current_street.get_node("Middle/地库入口").position.x
	await key(KEY_E)
	await create_timer(0.45).timeout
	check(not street.is_bright() and street.active_garage!=null,"in dark area")
	var hud = home.view.get_node("PsdHudOverlay")
	var hint = hud.root3840.get_node("BagHint")
	await capture("lamp-collapsed")
	await click(hint.get_global_rect().get_center()/3.0)
	var panel = home.surface_pack
	bag = panel.get_node("BagGrid")
	gear = panel.get_node("Equipment/WeaponsGrid")
	slot = home.battery_panel.get_node("BatteryGrid")
	check(panel.visible and not hint.visible and gear.is_visible_in_tree() and not slot.is_visible_in_tree(),"red shortcut opens equipment with slot closed")
	check(gear.get_parent().get_node("FlashlightKey").text=="1" and gear.get_parent().get_node("WrenchKey").text=="2", "same hotkeys on expedition")
	var icons = gear.items.get_children().filter(func(v):return v is TextureRect and v.texture == state.ITEM_DEFINITIONS.flashlight.texture)
	check(icons.size()==1 and is_zero_approx(icons[0].rotation),"same upright lamp on expedition")
	await capture("lamp-expanded")
	await click((gear.get_global_rect().position+Vector2.ONE*gear.cell_size/2)/3.0)
	check(slot.is_visible_in_tree() and not slot.get_global_rect().intersects(bag.get_global_rect()),"in-world equipment opens the same slot")
	var slot_frame: Rect2 = home.battery_panel.get_node("Frame").get_global_rect()
	check(slot_frame.end.y < home.surface_prompt.get_global_rect().position.y * 3.0 and slot_frame.size.x < slot.size.x * 1.3, "one-cell frame clears the interaction prompt")
	check(gear.get_parent().get_node("EquipmentBg").get_global_rect().end.y < 2160, "equipment art fits the screen")
	await capture("lamp-exploration")
	var socket: Vector2 = slot.get_global_rect().get_center()/3.0
	var spare: Vector2 = (bag.get_global_rect().end - Vector2.ONE * bag.cell_size/2.0)/3.0
	await drag(socket,spare)
	check(state.installed_charge==state.NO_CELL and state.entry_at("bag",Vector2i(4,3)).get("charge")==100,"drag cell out during exploration")
	await key(KEY_1)
	check(not state.flashlight_on,"empty lamp cannot light in the dark")
	await drag(spare,socket)
	await key(KEY_1)
	check(state.flashlight_on and state.supply_count("aaa")==0,"dragged battery enables the lamp in darkness")
	await key(KEY_B)
	check(hint.visible and not home.battery_panel.visible and state.flashlight_on,"closing B hides both grids without changing illumination")
	await key(KEY_B)
	await drag((gear.get_global_rect().position+Vector2(0.5,0.5)*gear.cell_size)/3.0,(bag.get_global_rect().position+Vector2(0.5,2.5)*bag.cell_size)/3.0)
	check(not state.flashlight_on and state.equipped_flashlight().is_empty() and not state.find_entry("bag",lamp.id).is_empty(),"unequipping via drag extinguishes lamp")
	await key(KEY_1)
	check(not state.flashlight_on,"charged lamp inside bag cannot light")
	await drag((gear.get_global_rect().position+Vector2(2.5,0.5)*gear.cell_size)/3.0,(bag.get_global_rect().position+Vector2(2.5,3.5)*bag.cell_size)/3.0)
	check(not state.find_entry("bag",wrench.id).is_empty(),"three-cell wrench can be dragged back to bag")
	await key(KEY_B)
	street.player_x = street.current_street.to_local(street.active_garage.get_node("Middle/汽车").global_position).x
	await tick()
	check(not street.nearby_vehicle().is_empty(),"standing in the garage car interaction area")
	await key(KEY_2)
	check(is_instance_valid(home.vehicle_panel) and not state.find_entry("pocket",wrench.id).is_empty(),"2 equips carried wrench and opens nearby vehicle")
	await capture("car-wrench")
	var vehicle: String = street.nearby_vehicle()
	if is_instance_valid(home.vehicle_panel):
		home.take_vehicle_part(vehicle,"bolts")
		check(state.supply_count("bolts")==1 and state.vehicle_part_taken(vehicle,"bolts"),"garage salvage transfers one real part")
	await key(KEY_2)
	check(not is_instance_valid(home.vehicle_panel),"second press closes vehicle")
	var absent = state.find_entry("pocket",wrench.id)
	state.pocket.erase(absent)
	await key(KEY_E)
	check(is_instance_valid(home.vehicle_panel) and home.vehicle_panel.get_children().filter(func(n):return n is Button and n.name!="Close" and n.disabled).size()==5,"no wrench blocks every part even after gear changed")
	await capture("car-no-wrench")
	home.take_vehicle_part(vehicle,"tire")
	check(not state.vehicle_part_taken(vehicle,"tire"),"cannot bypass missing wrench by calling take directly")
	home.queue_free()
	await tick()

func run() -> void:
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var state = home.state
	home.story.start()
	await tick()
	home.use_hotspot("bag")
	await tick()
	var screen = home.active_overlay_ui.root3840
	check(not screen.has_node("TransferHint"), "standalone bag has no transfer banner")
	var bag = screen.get_node("BagGrid")
	var item: Dictionary = state.entry_at("bag", Vector2i.ZERO)
	var id: int = item.id
	var count: int = state.inventory.size() + state.locker.size()
	await capture("bag-only")
	await click(center(bag, 0, 0), true)
	check(not state.find_entry("locker", id).is_empty() and state.find_entry("bag", id).is_empty(), "standalone bag Shift-click deposits")
	await click(screen.get_node("OpenLocker").get_global_rect().get_center() / 3.0)
	await create_timer(0.22).timeout
	check(home.active_overlay_ui.name == "LockerOverlay", "open locker from bag")
	if home.active_overlay_ui.name != "LockerOverlay":
		home.show_locker()
		await tick()
	screen = home.active_overlay_ui.root3840
	var locker = screen.get_node("LockerGrid")
	bag = screen.get_node("BagGrid")
	check(locker.get_viewport() == bag.get_viewport() and not locker.get_global_rect().intersects(bag.get_global_rect()), "two grids share viewport without overlap")
	if not state.find_entry("locker", id).is_empty():
		await click(center(locker, item.x, item.y), true)
	check(state.entry_at("bag", Vector2i.ZERO).get("id") == id and state.find_entry("locker", id).is_empty(), "locker Shift-click returns item")
	await check_drag_preview(home, bag, locker)
	await drag(center(bag, 0, 0), center(locker, 4, 1))
	check(state.entry_at("locker", Vector2i(4,1)).get("id") == id and state.find_entry("bag", id).is_empty(), "bag to locker drag")
	check(not screen.has_node("TransferHint"), "locker has no transfer banner after a drop")
	await capture("transfer")
	await drag(center(locker, 4, 1), center(bag, 0, 0))
	check(state.entry_at("bag", Vector2i.ZERO).get("id") == id, "locker to bag drag")
	await drag(center(bag, 0, 0), center(locker, 0, 0))
	check(state.entry_at("bag", Vector2i.ZERO).get("id") == id and state.inventory.size() + state.locker.size() == count, "occupied cells preserve both items")
	var multi: Dictionary = state.inventory.filter(func(e): return e.kind == "water")[0]
	await click(center(bag, multi.x, multi.y), true)
	check(state.find_entry("bag", multi.id).is_empty() and state.item_cells(state.find_entry("locker", multi.id)).size() == 2, "Shift-click transfers a two-cell bottle")
	home.close_overlay_ui()
	home.use_hotspot("gear")
	await tick()
	screen = home.view.get_node("PreparePage/ViewportContainer/Viewport/Root3840")
	for opened in [false, true]:
		for down in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_B
			key.physical_keycode = KEY_B
			key.pressed = down
			root.push_input(key, true)
		check(screen.get_node("BagGrid").visible == opened and screen.get_node("BagClosed").visible != opened, "B toggles the prepare bag and its hint")
	await tick()
	await capture("gear-transfer")
	await click(center(screen.get_node("BagGrid"), 0, 0), true)
	check(not state.find_entry("locker", id).is_empty() and state.inventory.size() + state.locker.size() == count, "prepare shares the locker")
	home.show_cabin()
	await tick()
	home.use_hotspot("locker")
	await tick()
	check(home.active_overlay_ui.root3840.has_node("BagGrid") and not state.find_entry("locker", id).is_empty(), "both grids on reopening locker")
	while state.add_supply("aaa", "bag"): pass
	await click(center(home.active_overlay_ui.root3840.get_node("LockerGrid"), item.x, item.y), true)
	check(not state.find_entry("locker", id).is_empty() and state.find_entry("bag", id).is_empty(), "full bag leaves source unchanged")
	home.close_overlay_ui()
	home.show_computer()
	home.show_map()
	home.map_scene.select_station("国权路")
	await tick()
	var move = home.map_scene._info_panel().get_node("MoveButton")
	check(move.disabled, "map button disabled during guidance")
	await capture("locked-travel")
	home.story.skip_tutorial()
	await tick()
	check(not move.disabled and move.material == null, "skip updates already-open map")
	home.map_scene.exit()
	home.queue_free()
	await tick()
	await check_flashlight()
	await check_backpack_and_cell()
	print("CABIN_TRANSFER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
