extends SceneTree
## Run with a graphical driver and --audio-driver Dummy. Headless skips button tweens.
var heard: Array[String] = []
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)

func hover(r: Control, key: String, visual: String) -> void:
	var button := r.get_node(key) as BaseButton
	var target := r.get_node(visual) as Control
	var start := target.position
	button.mouse_entered.emit()
	if button.has_meta("_jfx_tw"):
		await button.get_meta("_jfx_tw").finished
	check(target.position.y < start.y and target.scale.x > 1.0, key + " hover")
	button.mouse_exited.emit()
	if button.has_meta("_jfx_tw"):
		await button.get_meta("_jfx_tw").finished
	check(target.position.is_equal_approx(start) and target.scale.is_equal_approx(Vector2.ONE), key + " reset")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a graphical display for UI motion tests")
		quit(1)
		return
	var audio = root.get_node("AudioManager")
	audio.triggered.connect(func(id): heard.append(id))
	for entry in audio.BANK.values():
		for path in entry.files:
			check(audio._streams.get(path) is AudioStream, path)
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	await hover(menu.root3840, "StartBtn", "StartLbl")
	await hover(menu.root3840, "SettingsBtn", "SettingsBg")
	menu.queue_free()
	await process_frame
	var saves = load("res://scenes/ui/save_select.tscn").instantiate()
	root.add_child(saves)
	await process_frame
	await hover(saves.root3840, "BackBtn", "BackBg")
	await hover(saves.root3840, "CloseBtn", "CloseBg")
	saves.queue_free()
	await process_frame
	var h = load("res://scenes/game/home.tscn").instantiate()
	h.set_meta("content_preview", true)
	root.add_child(h)
	h.show_cabin()
	h.state.station = "四平路"
	h.state.mark_story("independent")
	await process_frame
	h.show_bag()
	await process_frame
	h.close_overlay_ui()
	await create_timer(0.25).timeout
	h.show_locker()
	await create_timer(0.32).timeout
	await hover(h.active_overlay_ui.root3840, "SortBtn", "SortLabel")
	h.close_overlay_ui()
	h.use_hotspot("gear")
	await process_frame
	var gear = h.gear_page()
	await hover(gear.root3840, "StartBtn", "StartLbl")
	await hover(gear.root3840, "SuitHeavyBtn", "SuitHeavyBg")
	gear.root3840.get_node("SuitHeavyBtn").pressed.emit()
	await create_timer(0.25).timeout
	gear.root3840.get_node("SuitNormalBtn").pressed.emit()
	h.confirm_departure()
	await process_frame
	var street = h.surface_block
	if is_instance_valid(street):
		check(street.footstep_audio.bus == "SFX", "footstep bus")
		street.set_process(false)
		street.move_horizontal(1, 0.1)
		check(street.footstep_audio.playing, "footsteps start")
		var entry = street.current_street.get_node("Middle/地库入口")
		street.player_x = entry.position.x
		street.refresh_scene()
		street.interact()
		check(street.active_garage != null, "garage entrance")
	for id in ["ui_hover", "amb_cabin", "bag_open", "bag_close", "locker_open", "locker_close", "suit_toggle", "depart_start", "amb_street", "garage_door", "amb_garage"]:
		check(id in heard, "missing " + id)
	print("UI_AUDIO: ", audio._streams.size(), " streams, ", errors, " failures, ", heard)
	h.queue_free()
	await process_frame
	await create_timer(1.2).timeout
	quit(1 if errors else 0)
