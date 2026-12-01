extends SceneTree

const SharedMap = preload("res://scripts/exploration/shared_map.gd")
const Layout = preload("res://scripts/exploration/scene_layout.gd")
const Content = preload("res://scripts/content/content_registry.gd")
const Presets = preload("res://scripts/ui/animation_presets.gd")
const Minimap = preload("res://scripts/surface_minimap.gd")
const Rail = preload("res://scripts/cabin_map.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	var source: Dictionary = Content.registry().shared_map
	var data := Content.read_json(source.level)
	var scene := load(source.layout) as PackedScene
	check(Layout.apply(data, scene).is_empty(), "all shipped street scenes and paired exits validate")
	check(data.scene_exits.size() == 4 and data.street_scenes.size() == 4, "two paired links and four authored street scenes")
	var layout := scene.instantiate()
	layout.get_node("North").display_name = "改名的北街"
	var revised := PackedScene.new()
	revised.pack(layout)
	layout.free()
	data = Content.read_json(source.level)
	check(Layout.apply(data, revised).is_empty() and data.scene_exits.size() == 4, "renaming a street does not break its stable links")
	var map_rows := {}
	for y in range(3):
		for x in range(5):
			map_rows[y * 5 + x] = {"grid":Vector2i(x,y), "underground":false}
	var window := Minimap.street_window(map_rows, 7)
	check(window.size() == 9 and window.has(7) and not window.has(5), "minimap limits a 15-street layout to a centered 3×3 window")
	check(not Minimap.street_window(map_rows, 8).has(6), "minimap window shifts with the active street")
	check(not Rail.route("邮电新村", "四平路").is_empty(), "open lines allow travel")
	Rail._network["closed_lines"] = Rail.LINES.map(func(line): return line[0])
	check(Rail.route("邮电新村", "四平路").is_empty(), "disabled lines are excluded from travel")
	Rail.reload_network()
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	home.state.station = "邮电新村"
	home.state.installed_charge = 100
	home.loadout = {"light":true,"heavy":true,"crowbar":false,"wrench":false}
	home.confirm_departure()
	await process_frame
	var street = home.surface_block
	check(is_instance_valid(street), "normal departure creates the shared map with authored streets")
	if not is_instance_valid(street):
		quit(1)
		return
	street.set_process(false)
	var deadline: int = home.state.trip_deadline_ms
	var loot: Array = home.state.trip_loot.duplicate()
	street.switch_street(0, 1648)
	check(street.interaction().get("kind") == "scene_exit", "east exit offers a switch prompt")
	street.interact()
	check(street.row == 1 and is_equal_approx(street.player_x, 116), "east exit leads to the configured west landing")
	check(home.state.trip_deadline_ms == deadline and home.state.trip_loot == loot, "street change keeps timer and trip loot")
	street.switch_street(2, 1500)
	street.interact()
	check(street.row == 3 and home.state.trip_timer_paused and street.size.x <= 920, "garage changes scene view and suspends radiation timing")
	street.player_x = 880
	street.move_horizontal(1, 2, true)
	check(street.player_x <= 940, "sprinting cannot pass through the authored barrier")
	street.player_x = 80
	street.interact()
	check(street.row == 2 and not home.state.trip_timer_paused and home.state.remaining_ms() > home.state.trip_limit() * 1000 - 100, "garage exit restores surface and resets the timer")
	home.free()
	var demo = load("res://scenes/ui/authoring_demo.tscn").instantiate()
	root.add_child(demo)
	var panel: Control = demo.get_node("pnl_settings")
	check(not panel.visible, "example panel starts hidden")
	demo.get_node("btn_settings").pressed.emit()
	await create_timer(0.45).timeout
	check(panel.visible and is_equal_approx(panel.position.x, 374), "open action precedes the slide-in animation, position %s" % panel.position)
	demo.get_node("pnl_settings/btn_close").pressed.emit()
	check(panel.visible, "close waits for slide-out")
	await create_timer(0.4).timeout
	check(not panel.visible, "close action hides the panel after the animation")
	var original := Presets.make(2, 0.25, Vector2(40, 0), 1)
	var bound := Presets.bind(original, panel)
	check(original.track_get_key_value(0, 0) == Vector2(40, 0) and bound.track_get_key_value(0, 0) == panel.position + Vector2(40, 0), "preset copies use the target's position without mutating the template")
	demo.free()
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with("--exported-scene="):
			continue
		var exported := load(argument.trim_prefix("--exported-scene=")) as PackedScene
		check(exported != null, "desktop export loads as a native PackedScene")
		if exported == null:
			continue
		var page := exported.instantiate()
		root.add_child(page)
		var settings := page.get_node("pnl_settings") as Control
		page.get_node("btn_settings").pressed.emit()
		check(settings.visible, "desktop exported open rule works in Godot")
		settings.get_node("btn_close").pressed.emit()
		check(not settings.visible, "desktop exported close rule works in Godot")
		page.free()
	if failures == 0:
		print("EDITOR_AUTHORING_OK")
	quit(1 if failures else 0)
