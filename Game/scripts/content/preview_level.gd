extends SceneTree
## Content editor preview starts an isolated session and never loads/writes a player slot.
func _initialize() -> void:
	call_deferred("preview")

func preview() -> void:
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview",true)
	root.add_child(home)
	var side_street := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--preview-station="): home.state.station = argument.trim_prefix("--preview-station=")
		elif argument.begins_with("--preview-street="): side_street = argument.trim_prefix("--preview-street=")
	if not home.STREET_DISTRICT.has_station(home.state.station):
		push_error("未开放的街景，无法试玩：" + home.state.station)
		quit(1)
		return
	# Equip the preview's real starter items without modifying a player save.
	for item in home.state.locker:
		if item.kind == "flashlight":
			home.state.auto_place({"source":"locker","id":item.id}, "pocket")
			break
	home.state.replace_battery()
	# The editor's isolated preview needs a funded deposit to use the advanced suit.
	home.state.account = home.state.HEAVY_DEPOSIT + home.state.suit_rent(true)
	home.loadout = {"inventory_tools":true,"heavy":true}
	home.confirm_departure()
	# Preview an ordinary block at its spawn without inventing a station or loading an arbitrary file.
	if not side_street.is_empty() and is_instance_valid(home.surface_block):
		var surface = home.surface_block
		for room in surface.rooms.values():
			if room.scene_file_path == side_street:
				surface.visited.clear()
				surface.change_street(room, room.spawn())
				home.refresh_surface_light()
				break
	home.state.trip_deadline_ms = Time.get_ticks_msec()+3600000
