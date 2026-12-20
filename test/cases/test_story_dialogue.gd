extends SceneTree

var checks := 0
var failures := 0
var home
var d
var s

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label + " / active=" + d.active_id + " " + str(s.story))

func tick(count := 2) -> void:
	for i in count: await process_frame

func flush(id: String) -> void:
	for i in 60:
		if d.active_id!=id or not d.ui.panel or d.ui.controls.visible: return
		d.advance()

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event,true)

func run() -> void:
	root.size = Vector2i(1280,720)
	home = load("res://scenes/game/home.tscn").instantiate()
	root.add_child(home)
	if home.screen=="rules": home.dismiss_rules()
	s=home.state
	d=home.story
	d.start()
	await tick(3)
	check(d.active_id=="A01" and not d.ui.blocking,"Opening is a walking call")
	var spot=d.spot
	var hero=d.player
	check(not spot.nearby,"out of range")
	hero.position.x=spot.position.x-220
	await tick()
	check(spot.nearby and spot.get_node("Glow").visible,"nearby highlight")
	key(KEY_E)
	await tick()
	check(d.active_id=="E01" and d.ui.blocking and not hero.visible,"E opens portrait")
	flush("E01")
	await tick()
	check(d.active_id=="A01" and hero.visible and not s.has_story("resident"),"return to call without changing story")
	key(KEY_E)
	check(d.active_id=="E02","chat rotation")
	key(KEY_ESCAPE)
	await tick()
	check(d.active_id=="A01" and not d.ui.blocking,"close and restore")
	flush("A01")
	check(s.story.waiting and not d.ui.panel,"wait for computer")
	home.show_computer()
	await tick()
	check(d.active_id=="A02","computer trigger")
	home.show_map()
	await tick()
	home.map_scene.select_station("同济大学")
	await tick()
	check(d.active_id=="A02","wrong station does not progress")
	home.map_scene.select_station("四平路")
	await tick()
	check(d.active_id=="A03","station details")
	home.map_scene.exit()
	await tick()
	check(home.screen=="computer" and d.active_id=="A04","return to desktop")
	home.show_cabin()
	home.use_hotspot("gear")
	await tick()
	check(d.active_id=="A05","prepare")
	var page=home.view.get_node("PreparePage/ViewportContainer/Viewport/Root3840")
	page.get_node("StoryLight").pressed.emit()
	flush("A05")
	check(s.carried_tools().light and d.active_id=="A06","light actually carried")
	flush("A06")
	check(d.active_id=="A07","charged cell preinstalled")
	page.get_node("StartBtn").pressed.emit()
	await tick()
	check(home.screen=="surface" and d.active_id=="A08","surface call")
	var remain=s.remaining_ms()
	await create_timer(0.09).timeout
	check(s.remaining_ms()==remain,"forced radio stops clock")
	flush("A08")
	check(s.story_clock_ms==-1 and home.view.can_process(),"return control")
	home.surface_block.move_horizontal(1,0.2)
	await tick()
	check(d.active_id=="A09","movement hook")
	s.add_supply("water","pocket")
	s.trip_deadline_ms=Time.get_ticks_msec()-50
	home.check_trip_timeout()
	await tick()
	check(d.active_id=="B01" and s.pocket.size()>0 and not s.has_story("returned"),"timeout during lesson")
	d.skip_tutorial()
	s.account = 1000
	home.use_hotspot("gear")
	home.confirm_departure()
	await tick()
	check(d.active_id=="D01","first solo trip")
	s.enter_trip_shelter()
	await tick()
	check(d.active_id=="D02" and s.has_story("explored"),"shelter meeting")
	flush("D02")
	d.select(1)
	flush("D03")
	flush("D04")
	d.select(0)
	check(s.has_story("cell"),"cell recorded")
	flush("D05")
	flush("D07")
	flush("D08")
	check(s.has_story("companion") and not s.has_story("resident"),"companion distinct from resident")
	s.leave_trip_shelter()
	s.trip_deadline_ms=Time.get_ticks_msec()-10
	home.check_trip_timeout()
	await tick()
	check(d.active_id=="D10","two rescued")
	flush("D10")
	flush("D11")
	flush("D12")
	d.submit("小满")
	flush("D13")
	d.submit("青梨")
	flush("D14")
	await tick()
	check(s.has_story("resident") and d.resolve("{钼钼}和{阿锈}")=="小满和青梨","naming")
	var clone=home.State.new()
	var payload=JSON.parse_string(JSON.stringify(s.save_data()))
	check(clone.load_data(payload,home.Rail.STATIONS.keys()) and clone.story.get("钼钼")=="小满","save/load")
	home.use_hotspot("gear")
	await tick()
	flush("E04")
	home.confirm_departure()
	await tick()
	d.elapsed=9.99
	d._process(0.02)
	check(d.active_id=="F01","pickup call after threshold")
	flush("F01")
	check(s.has_story("pickup_unlocked"),"finish once")
	s.end_trip()
	home.show_cabin()
	s.station="复旦大学"
	s.auto_repair_level=2
	s.record_trade("demand","copper")
	await tick()
	check(d.active_id=="G01","all four tasks")
	flush("G01")
	home.show_computer()
	await tick()
	home.view._toggle_contact()
	await tick()
	check(d.active_id=="G04","install")
	flush("G04")
	flush("H01")
	flush("H02")
	d.select(0)
	flush("H04")
	d.select(0)
	flush("H06")
	check(s.has_story("appointment") and s.story.balance==0,"message completed")
	s.station="抚顺路"
	home.show_cabin()
	await tick()
	check(d.active_id=="I01","appointment on arrival")
	flush("I01")
	home.show_cabin()
	await tick()
	check(s.has_story("meeting") and d.active_id.is_empty(),"no duplicate meeting")
	home.queue_free()
	await tick()
	print("DIALOGUE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
