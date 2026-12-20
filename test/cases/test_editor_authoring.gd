extends SceneTree

const Presets = preload("res://scripts/ui/animation_presets.gd")
const Rail = preload("res://scripts/cabin_map.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	check(not Rail.route("同济大学", "四平路").is_empty(), "open lines allow travel")
	var availability = Rail.LINE_AVAILABILITY
	var original_disconnected: PackedInt32Array = availability.disconnected_lines
	availability.disconnected_lines = PackedInt32Array(Rail.LINES.map(func(line): return line[0]))
	check(Rail.route("同济大学", "四平路").is_empty(), "disabled lines are excluded from travel")
	availability.disconnected_lines = original_disconnected
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	home.state.station = "四平路"
	home.state.installed_charge = 100
	home.loadout = {"light":true,"heavy":true,"crowbar":false,"wrench":false}
	home.confirm_departure()
	await process_frame
	var street = home.surface_block
	street.set_process(false)
	var siping = street.current_street
	var entry = siping.get_node("Middle/地库入口")
	street.player_x = entry.area_bounds(siping, "Interaction/Shape").get_center().x
	street.interact()
	var garage = street.active_garage
	check(garage != null and home.state.sheltered_ms > 0, "authored garage pauses the expedition")
	if garage != null:
		var exit_node = garage.get_node("Middle/地库出口")
		street.player_x = exit_node.area_bounds(siping, "Interaction/Shape").get_center().x
		street.interact()
		check(street.active_garage == null and home.state.sheltered_ms < 0 and home.state.remaining_ms() > home.state.trip_limit() * 1000 - 200, "authored garage exit restarts the expedition clock")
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
