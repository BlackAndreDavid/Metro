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
	var move = home.map_scene.view.get_node("InfoPanel/MoveButton")
	check(move.disabled, "map button disabled during guidance")
	await capture("locked-travel")
	home.story.skip_tutorial()
	await tick()
	check(not move.disabled and move.material == null, "skip updates already-open map")
	home.map_scene.exit()
	home.queue_free()
	await tick()
	print("CABIN_TRANSFER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
