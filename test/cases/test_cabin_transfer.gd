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
	return (grid.get_global_rect().position + grid.cell_origin(Vector2i(x,y)) + Vector2.ONE * grid.cell_size * 0.5 - grid.get_scroll_offset()) / 3.0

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
	locker.set_scroll_offset(Vector2(0, locker.cell_origin(origin).y))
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
	check(state.add_supply("wrench", "locker"), "stock a wrench for equipment and vehicle tests")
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
	await drag(center(bag,0,0),center(gear,0,0))
	check(state.installed_charge==100 and state.supply_count("aaa")==0 and not slot.is_visible_in_tree(),"drop AAA on equipped lamp without opening its slot")
	await click(center(gear,0,0))
	check(slot.is_visible_in_tree() and slot.size==Vector2.ONE*slot.cell_size and slot._cells_layer.get_child_count()==1,"clicking lamp opens exactly one cell")
	await drag(center(slot,0,0),center(bag,0,0))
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
	var lamp_center: Vector2 = (gear.get_global_rect().position+Vector2.ONE*gear.cell_size/2)/3.0
	await click(lamp_center)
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
	check(state.installed_charge==100,"explicit slot still accepts the battery during exploration")
	await drag(socket,spare)
	await click(lamp_center)
	await drag(spare,lamp_center)
	check(state.installed_charge==100 and not slot.is_visible_in_tree(),"drop AAA on lamp during exploration with slot closed")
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
		check(state.supply_count("bolts")==1 and state.vehicle_remaining(vehicle,"bolts") == 9,"garage salvage transfers one real part")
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

func scroll(at: Vector2, button: MouseButton, carrying := false) -> void:
	motion(at, Vector2.ZERO, carrying)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if carrying else 0
		event.pressed = down
		event.factor = 1.0
		root.push_input(event, true)
	await tick()

func check_locker_orientation(state, bag, locker) -> void:
	# Drag from the bottom half of a standing RAM stick, with the locker scrolled.
	var stick = state.make_entry("ram_stick", Vector2i(4,0), false)
	var horizontal = state.make_entry("water", Vector2i(3,2), true)
	state.inventory.append(stick)
	state.inventory.append(horizontal)
	bag.refresh()
	await tick()
	var target := center(locker,9,5)
	await hold_drag(center(bag,4,1), target)
	var preview: Array = locker._target_cells.duplicate()
	check(locker._target_valid and preview.size() == 2 and Vector2i(9,4) in preview and Vector2i(9,5) in preview, "upright RAM highlights two rows with the lower cell grabbed")
	await capture("locker-ram-preview")
	mouse_button(target, false)
	await tick()
	var card = locker._items_layer.get_node_or_null("Locker_" + str(stick.id))
	check(card != null and card.size == Vector2(1,2) * locker.cell_size and card.get_child(1).rotation == 0.0, "RAM stays upright when released")
	await capture("locker-ram-placed")
	await drag(center(locker,9,4), center(locker,7,4))
	check(state.entry_at("locker",Vector2i(7,4)).get("id") == stick.id and state.entry_at("locker",Vector2i(7,5)).get("id") == stick.id, "moving by the top cell in the locker preserves direction")
	await drag(center(locker,7,5), center(bag,4,1))
	check(state.entry_at("bag",Vector2i(4,0)).get("id") == stick.id and not stick.rotated, "RAM returns to the same two bag cells")
	target = center(locker,10,3)
	await hold_drag(center(bag,4,2), target)
	preview = locker._target_cells.duplicate()
	check(locker._target_valid and preview.size() == 2 and Vector2i(9,3) in preview and Vector2i(10,3) in preview, "horizontal bottle keeps the right-hand grip")
	mouse_button(target, false)
	await tick()
	await drag(center(locker,10,3), center(bag,4,2))
	check(state.entry_at("bag",Vector2i(3,2)).get("id") == horizontal.id and horizontal.rotated, "horizontal bottle round trip")
	state.inventory.erase(stick)
	state.inventory.erase(horizontal)
	bag.refresh()
	await tick()

func check_shared_locker() -> void:
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var s = home.state
	s.station = "四平路"
	s.account = 1200
	s.locker.clear()
	for x in [0,1,4,5]:
		s.locker.append(s.make_entry("water",Vector2i(x,0),false))
	var ram = s.make_entry("ram_stick",Vector2i(6,1),true)
	s.locker.append(ram)
	s.locker.append(s.make_entry("aaa",Vector2i(2,0),false))
	s.locker.append(s.make_entry("ration",Vector2i(3,0),false))
	s.locker.append(s.make_entry("small_backpack",Vector2i(8,0),false))
	var before: Array = s.locker.duplicate(true)
	home.use_hotspot("locker")
	await tick()
	var locker = home.active_overlay_ui.root3840.get_node("LockerGrid")
	var angles := {}
	for entry in s.locker:
		angles[entry.id] = locker._items_layer.get_node("Locker_%d" % entry.id).get_child(1).rotation
	await capture("same-locker-cabin")
	home.close_overlay_ui()
	home.use_hotspot("gear")
	await tick()
	var page = home.gear_page().root3840
	locker = page.get_node("LockerGrid")
	for entry in s.locker:
		var card = locker._items_layer.get_node("Locker_%d" % entry.id)
		check(card.get_child(1).rotation == angles[entry.id] and card.size == Vector2(s.item_rect(entry).size * locker.cell_size), "same orientation and footprint across screens: %s" % entry.id)
	check(s.locker == before, "changing screens leaves every stored item untouched")
	await capture("same-locker-top")
	var cursor := center(locker,0,0)
	await scroll(cursor, MOUSE_BUTTON_WHEEL_DOWN)
	check(locker.get_scroll_offset() == Vector2(0,90), "one notch reveals half a row just like trade")
	await capture("same-locker-scroll")
	await scroll(cursor, MOUSE_BUTTON_WHEEL_UP)
	check(locker.get_scroll_offset() == Vector2.ZERO, "one reverse notch restores the top")
	for i in ceili(locker.size.y / 90.0):
		await scroll(cursor, MOUSE_BUTTON_WHEEL_DOWN)
	await capture("same-locker-bottom")
	var pos := center(locker,9,4)
	var offset: Vector2 = locker.get_scroll_offset()
	await hold_drag(center(locker,7,1),pos)
	await scroll(pos,MOUSE_BUTTON_WHEEL_UP,true)
	check(locker.get_scroll_offset() == offset and locker._target_valid and Vector2i(9,4) in locker._target_cells and Vector2i(9,5) in locker._target_cells, "wheel turns horizontal RAM upright without moving the locker")
	check(ram.rotated and ram.x == 6, "turning the preview has not changed storage")
	await capture("same-locker-rotate")
	mouse_button(pos,false)
	await tick()
	check(not ram.rotated and ram.x == 9 and ram.y == 4, "rotated RAM lands on the preview cells")
	var bag = page.get_node("BagGrid")
	var dest := center(bag,4,1)
	await hold_drag(center(locker,9,5),dest)
	await scroll(dest,MOUSE_BUTTON_WHEEL_DOWN,true)
	check(not bag._target_valid, "turn at the right edge is rejected")
	mouse_button(dest,false)
	await tick()
	check(not ram.rotated and ram.x == 9 and ram.y == 4, "cancelled turn keeps the old direction")
	home.show_cabin()
	await tick()
	home.use_hotspot("locker")
	await tick()
	locker = home.active_overlay_ui.root3840.get_node("LockerGrid")
	check(locker._items_layer.get_node("Locker_%d" % ram.id).size == Vector2(1,2)*locker.cell_size, "reopened cabin shows the committed rotation")
	dest = center(locker,5,4)
	await hold_drag(center(locker,9,5),dest)
	await scroll(dest,MOUSE_BUTTON_WHEEL_DOWN,true)
	check(locker._target_valid and Vector2i(6,4) in locker._target_cells, "wheel in cabin rotates around the grabbed cell")
	mouse_button(dest,false)
	await tick()
	check(ram.rotated and ram.x == 5 and ram.y == 4, "cabin rotation crosses the usual page break")
	home.close_overlay_ui()
	home.use_hotspot("gear")
	await tick()
	locker = home.gear_page().root3840.get_node("LockerGrid")
	check(locker.cell_origin(Vector2i(6,4)) - locker.cell_origin(Vector2i(5,4)) == Vector2.RIGHT * locker.cell_size, "the page break avoids items already spanning the middle")
	check(locker._cells_layer.get_child_count() == 84, "no cell lost at the page break")
	var lower := Vector2i(locker._split_column, 0)
	check(locker.cell_origin(lower).y == locker.cell_origin(Vector2i(0,6)).y + locker.cell_size, "no blank rows where unequal sections meet")
	await scroll(locker.get_global_rect().get_center() / 3.0, MOUSE_BUTTON_WHEEL_DOWN)
	var local: Vector2 = center(locker,lower.x,0) * 3.0 - locker.get_global_rect().position
	check(Rect2(Vector2.ZERO,locker.size).has_point(local) and locker._cell_for(local,{}) == lower, "scrolled lower section maps to its original cells")
	locker.set_scroll_offset(Vector2(0,locker.cell_origin(Vector2i(5,4)).y))
	bag = home.gear_page().root3840.get_node("BagGrid")
	await drag(center(locker,6,4),center(bag,4,2))
	check(ram.rotated and s.entry_at("bag",Vector2i(3,2)).get("id") == ram.id, "RAM moves from the adjusted page to the bag, still horizontal")
	home.confirm_departure()
	await create_timer(0.6).timeout
	await key(KEY_B)
	bag = home.surface_pack.get_node("BagGrid")
	# Departure copies the inventory. Follow the ID into the active trip.
	ram = s.find_entry("bag", ram.id)
	check(ram.rotated and s.entry_at("bag",Vector2i(4,2)).get("id") == ram.id, "same horizontal RAM in the exploration bag")
	var start: Vector2 = (bag.get_global_rect().position + Vector2(4.5,2.5) * bag.cell_size) / 3.0
	dest = (bag.get_global_rect().position + Vector2(4.5,1.5) * bag.cell_size) / 3.0
	await hold_drag(start,dest)
	await scroll(dest,MOUSE_BUTTON_WHEEL_UP,true)
	check(home.selection.get("rotated") == false and bag.drag_cell() == Vector2i(4,1), "exploration wheel rotates the same RAM around the right end")
	mouse_button(dest, false)
	await tick()
	check(not ram.rotated and s.entry_at("bag",Vector2i(4,1)).get("id") == ram.id, "exploration uses the new rotation when released")
	await capture("same-locker-exploration")
	home.return_to_cabin()
	await create_timer(0.5).timeout
	home.queue_free()
	await tick()

func check_ground_and_scroll() -> void:
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var s = home.state
	s.station = "四平路"
	s.account = 1200
	check(s.add_supply("wrench", "locker"), "stock a wrench for scrolling")
	var last = s.make_entry("aaa", Vector2i(11, 6), false)
	last.charge = 37
	s.locker.append(last)
	var lamp = s.locker.filter(func(e): return e.kind == "flashlight")[0]
	s.place({"source":"locker","id":lamp.id,"rotated":false}, "pocket", Vector2i.ZERO)
	s.installed_charge = 72
	home.use_hotspot("gear")
	await tick()
	var page = home.gear_page().root3840
	var locker = page.get_node("LockerGrid")
	check(page.get_node("DragHintLbl").text == "滚动翻页" and page.get_node("DragHintLbl").get_theme_font_size("font_size") == page.get_node("BackLbl").get_theme_font_size("font_size"), "short scroll hint matches back label size")
	check(page.get_node("PocketTitle").text == "口袋" and not page.has_node("FlashlightStrip"), "labeled pocket without strips")
	check(locker._cells_layer.get_child_count() == 84 and locker._content.size.x <= locker.size.x and locker._content.size.y > locker.size.y, "locker uses vertical viewport without loss")
	await capture("prep-pocket")
	var wrench = s.locker.filter(func(e): return e.kind == "wrench")[0]
	var cursor := center(locker, wrench.x, wrench.y)
	await scroll(cursor, MOUSE_BUTTON_WHEEL_DOWN)
	check(locker.get_scroll_offset() == Vector2(0,90), "wheel over a tool scrolls by 90 viewport pixels")
	for i in ceili(locker.size.y / 90.0):
		await scroll(cursor, MOUSE_BUTTON_WHEEL_DOWN)
	check(locker.get_scroll_offset().y == locker._content.size.y - locker.size.y, "wheel reaches final locker row")
	var bag = page.get_node("BagGrid")
	await check_locker_orientation(s, bag, locker)
	await drag(center(locker,11,6),center(bag,4,3))
	check(s.entry_at("bag",Vector2i(4,3)).get("id") == last.id, "drag out of last locker cell")
	await drag(center(bag,4,3),center(locker,11,6))
	check(s.entry_at("locker",Vector2i(11,6)).get("id") == last.id, "drop into scrolled last cell")
	await drag(center(locker,11,6),center(page.get_node("WeaponsGrid"),4,0))
	check(s.entry_at("pocket",Vector2i(4,0)).get("id") == last.id, "transfer to pocket while scrolled")
	s.auto_repair_level = 1
	home.confirm_departure()
	await create_timer(0.6).timeout
	var area = home.surface_block
	area.place_player(1270)
	area.camera_x = area.camera_bound(area.player_x)
	await key(KEY_B)
	bag = home.surface_pack.get_node("BagGrid")
	var gear = home.surface_pack.get_node("Equipment/WeaponsGrid")
	check(gear.get_parent().get_node("PocketTitle").text == "口袋" and not gear.get_parent().has_node("SuitCellStrip"), "matching pocket label on expedition")
	var start: Vector2 = (bag.get_global_rect().position + Vector2.ONE * bag.cell_size * 0.5) / 3.0
	var item = s.entry_at("bag",Vector2i.ZERO)
	var original_id: int = item.id
	var tip = bag._make_custom_tooltip(bag._get_tooltip(Vector2.ONE))
	check(tip.get_theme_font_size("font_size") == 3 * home.surface_prompt.get_theme_font_size("font_size") and tip.get_theme_font("font") == home.surface_prompt.get_theme_font("font"), "bag tooltip matches the extraction prompt after downscaling")
	check(tip.text.get_slice("\n", 0) == s.item_name(item.kind) + " · 100%" and tip.text.contains(s.ITEM_DEFINITIONS[item.kind].description), "battery keeps charge and description without rarity or dimensions")
	var water = s.entries("bag").filter(func(e): return e.kind == "water")[0]
	var water_tip = bag._get_tooltip(bag.cell_origin(Vector2i(water.x, water.y)) + Vector2.ONE)
	check(water_tip.get_slice("\n", 0) == s.item_name(water.kind), "multi-cell item heading shows only its name")
	tip.free()
	motion(start, Vector2.ZERO, false)
	if not OS.get_environment("METRO_CAPTURE_DIR").is_empty():
		await create_timer(1.1).timeout
		await capture("bag-description")
	var total: int = area.LOOT.size()
	var found: Dictionary = s.collected.duplicate(true)
	await drag(start,Vector2(1110,100))
	check(s.trip_drops.is_empty() and not s.find_entry("bag",original_id).is_empty(), "minimap drop leaves item alone")
	var world_pos := Vector2(702,460)
	await drag(start,world_pos)
	check(s.trip_drops.size() == 1 and s.find_entry("bag",original_id).is_empty(), "native bag drag creates one drop")
	if s.trip_drops.is_empty():
		home.queue_free()
		await tick()
		return
	await key(KEY_B)
	var marker = area.loot_pieces[total]
	check(marker.visible and area.can_take(total), "marker is at player's feet")
	check(home.surface_prompt.text.contains("拾取") and home.surface_prompt.text.contains(s.item_name(item.kind)), "closing bag immediately restores the nearest item prompt")
	await capture("world-drop")
	area.place_player(1750)
	await tick()
	check(not area.can_take(total), "no remote pickup")
	area.place_player(1270)
	await tick()
	await key(KEY_E)
	check(not s.find_entry("bag",original_id).is_empty() and s.trip_drops.is_empty() and s.collected == found, "E recovers original id without authored loot credit")
	await key(KEY_B)
	var pocket: Vector2 = (gear.get_global_rect().position + gear.cell_origin(Vector2i(4,0)) + Vector2.ONE * gear.cell_size * 0.5) / 3.0
	await drag(pocket, world_pos)
	check(area.LOOT.size() == total + 1 and s.trip_drops.get(total,{}).get("charge") == 37, "reuse marker for partially charged pocket battery")
	await key(KEY_B)
	area.place_player(area.current_street.get_node("Middle/地库入口").position.x)
	await key(KEY_E)
	check(area.active_garage != null and not marker.visible and not area.can_take(total), "outdoor item hidden underground")
	await key(KEY_E)
	area.place_player(1270)
	await tick()
	check(area.active_garage == null and marker.visible, "outdoor drop restored after garage")
	var before: Array = s.inventory.duplicate(true)
	var before_pocket: Array = s.pocket.duplicate(true)
	while s.add_supply("aaa", "bag"): pass
	while s.add_supply("aaa", "pocket"): pass
	await key(KEY_E)
	check(s.trip_drops.has(total) and marker.visible, "full inventory leaves item in scene")
	s.inventory.assign(before)
	s.pocket.assign(before_pocket)
	await key(KEY_E)
	check(s.find_entry("bag",last.id).get("charge") == 37 and s.trip_drops.is_empty(), "same battery retains its partial charge")
	await key(KEY_B)
	await drag((gear.get_global_rect().position + Vector2.ONE*gear.cell_size*0.5)/3.0, world_pos)
	check(s.trip_drops.get(total,{}).get("cell_charge") == 72 and s.equipped_flashlight().is_empty(), "dropped lamp retains installed cell")
	await key(KEY_B)
	await key(KEY_E)
	check(s.find_entry("bag",lamp.id).get("cell_charge") == 72, "recovered lamp still holds its own battery")
	await key(KEY_B)
	await drag(start, world_pos)
	check(not s.trip_drops.is_empty(), "final item stays on ground until departure")
	await drag(start + Vector2.RIGHT * bag.cell_size / 3.0, world_pos)
	check(s.trip_drops.size() == 2 and marker.global_position.distance_to(area.loot_pieces[total + 1].global_position) > 30, "two items dropped in place stay distinct")
	home.return_to_cabin()
	check(s.trip_drops.is_empty() and s.trip_loot.is_empty(), "trip drops end at extraction")
	await create_timer(0.5).timeout
	home.queue_free()
	await tick()

func check_bag_lamp_source() -> void:
	var state = load("res://scripts/cabin_state.gd").new()
	var lamp: Dictionary = state.entry_at("locker", Vector2i.ZERO)
	var cell: Dictionary = state.entry_at("bag", Vector2i.ZERO)
	cell.charge = 37
	cell.loot_source = "point/test_room/cell"
	check(state.auto_place({"source":"locker","id":lamp.id}, "bag").is_empty(), "move empty lamp into bag")
	var target := Vector2i(lamp.x, lamp.y)
	check(state.place({"source":"bag","id":cell.id,"rotated":false}, "bag", target), "install found battery in bag")
	check(lamp.cell_charge == 37 and lamp.get("cell_source") == cell.loot_source and state.find_entry("bag", cell.id).is_empty(), "bag lamp keeps charge and pickup source after consuming the cell")

func run() -> void:
	check_bag_lamp_source()
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var state = home.state
	home.story.start()
	await tick()
	# A drained cell still occupies the lamp, so the blocked-drop checks must reject a replacement.
	var stored_lamp: Dictionary = state.entry_at("locker", Vector2i.ZERO)
	stored_lamp.cell_charge = 0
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
	check(stored_lamp.cell_charge == 0 and state.entry_at("bag", Vector2i.ZERO).get("id") == id and state.inventory.size() + state.locker.size() == count, "direct drop leaves an installed empty cell in place")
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
	await check_shared_locker()
	await check_ground_and_scroll()
	print("CABIN_TRANSFER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
