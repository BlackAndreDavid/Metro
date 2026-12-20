extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	home.state.station = "国权路"
	home.state.installed_charge = 100
	home.loadout = {"light": true, "heavy": true, "crowbar": false, "wrench": false}
	home.confirm_departure()
	var surface = home.surface_block
	if not is_instance_valid(surface) or surface.current_street.display_name != "国权路":
		push_error("New station is not available through normal departure")
		home.free()
		quit(1)
		return
	surface.set_process(false)
	var id := OS.get_cmdline_user_args()[0]
	var first = surface.passages[id].filter(func(endpoint): return endpoint[0] == surface.current_street)[0][1]
	var other = surface.destination(first)
	var art: Sprite2D = first.get_node("Art")
	var other_art: Sprite2D = other[1].get_node("Art")
	var passed := art.texture.resource_path.ends_with("/link_front.png") and other_art.texture == art.texture
	passed = passed and is_equal_approx(art.rotation, PI / 2.0) and is_equal_approx(other_art.rotation, -PI / 2.0)
	passed = passed and first.name == &"前往邮电新村" and other[1].name == &"前往国权路"
	surface.player_x = 2700.0
	passed = passed and surface.interaction().get("caption") == "走向邮电新村"
	surface.interact()
	passed = passed and surface.current_street == other[0] and surface.current_street.is_ancestor_of(surface.station_nodes["邮电新村"])
	var landing: Vector2 = other[1].arrival(surface.current_street)
	passed = passed and is_equal_approx(surface.player_x, landing.x)
	surface.player_x = 3100.0
	passed = passed and surface.interaction().get("caption") == "返回国权路"
	surface.interact()
	passed = passed and surface.current_street.display_name == "国权路"
	home.free()
	if passed: print("STREET_GRAPH_RUNTIME_OK")
	else: push_error("Generated arrows, custom hints or bidirectional travel did not match the saved link")
	quit(0 if passed else 1)
