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
