extends SceneTree

const Quests = preload("res://scripts/core/quest_system.gd")
const State = preload("res://scripts/cabin_state.gd")
const Rail = preload("res://scripts/cabin_map.gd")
var failures := 0
var home
var toast
var story
var state
var shots := OS.get_environment("METRO_CAPTURE_DIR")
var graphical := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok: print("PASS ",label)
	else:
		failures += 1
		push_error(label)

func settle() -> void:
	await create_timer(.46 if graphical else .055).timeout
	await process_frame

func shot(label: String) -> void:
	if not graphical or shots.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(label+".png"))

func story_end(id: String) -> void:
	story.active_id = id
	story.p.root = id
	story.finish_node()

func notice(id: String, completed := false) -> void:
	await settle()
	var ok: bool = not toast.current.is_empty() and toast.current.task.id==id and toast.current.completed==completed
	check(ok and toast._card.visible,("finished " if completed else "accepted ")+id)
	if ok:
		check(toast._title.size.x <= 930 and toast._body.size.y <= 120,"text within card "+id)
		if id=="a_sell_material":
			await shot("accepted")
			home.show_settings()
			var elapsed: float = toast._elapsed
			await settle()
			check(not toast._card.visible and toast._elapsed == elapsed, "active notice hidden and timer frozen in settings")
			home.settings_panel.close()
			await settle()
			check(toast._card.visible and toast.current.task.id == id, "active notice resumes after settings")
		if id=="a_explore_shelter": await shot("completed")
		if id=="m_hospital_med" and not completed: await shot("hospital")
		if id=="a_auto_repair_2" and not completed and graphical:
			await create_timer(4.65).timeout
			check(toast.current.is_empty(),"automatic dismissal")
		else:
			var event := InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
			event.position=toast._card.position+Vector2(50,40)
			event.global_position=event.position
			event.pressed=true
			root.push_input(event,true)
			event.pressed=false
			root.push_input(event,true)
			await settle()
			check(toast.current.is_empty() or toast.current.task.id!=id or toast.current.completed!=completed,"click advances queue "+id)

func run() -> void:
	root.size=Vector2i(1280,720)
	home=load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview",true)
	root.add_child(home)
	current_scene=home
	story=home.story
	story.set_process(false)
	story.start()
	state=home.state
	toast=home.quest_toast
	var path:String=home.save_path
	home.show_computer()
	await create_timer(1.35 if graphical else .1).timeout
	var desk=home.view
	check(desk._todo_items.size()==3 and desk._todo_rows_box.has_node("TodoCheck_2"),"three legacy todos")
	desk._on_toggle_todo_item(1)
	check(desk._todo_items[1].done,"legacy checkbox still interactive")
	home.show_cabin()
	await settle()
	state.record_trade("demand","copper")
	check(state.has_story("sold") and toast.pending.is_empty(),"retroactive sale")
	story_end("B16")
	story.ui.blocking=true
	await settle()
	check(toast.pending.size()==4 and toast.current.is_empty() and not toast._card.visible,"four notices held for story")
	check(toast.pending[0].task.done and Quests.has_unseen(state),"credited once and unread")
	story.ui.blocking=false
	await notice("a_sell_material")
	await notice("a_explore_shelter")
	await notice("a_shelter_battery")
	await notice("a_auto_repair_2")
	check(toast.current.is_empty() and toast.pending.is_empty(),"exactly four initial receipts")
	home.show_computer()
	await create_timer(1.35 if graphical else .1).timeout
	desk=home.view
	check(desk._todo_dot.visible,"unread dot on desktop")
	await shot("unread")
	desk._toggle_todo()
	await settle()
	check(not desk._todo_dot.visible and not Quests.has_unseen(state),"opening clears dot")
	check(not desk._todo_rows_box.has_node("TodoCheck_0") and desk._todo_rows_box.has_node("QuestScroll/QuestList/a_sell_material"),"read-only rows")
	await shot("todos")
	home.show_settings()
	story.notify("shelter")
	await settle()
	check(not toast.visible or not toast._card.visible,"settings suppress notice")
	home.settings_panel.close()
	await notice("a_explore_shelter",true)
	state.sheltered_ms=2000
	story.notify("pickup/suit_cell")
	state.sheltered_ms=-1
	await notice("a_shelter_battery",true)
	state.station="同济大学"
	state.account=2000
	state.enroll_auto_repair(1)
	check(Quests.get_visible_quests(state)[3].progress_text.contains("1 / 2"),"live repair progress")
	state.enroll_auto_repair(2)
	await notice("a_auto_repair_2",true)
	await notice("a_meet_fudan")
	story_end("G01")
	await notice("a_meet_fudan",true)
	story_end("H06")
	await notice("m_fushun_meet")
	story_end("I01")
	check(story.active_id == "I01-A" and not state.has_story("meeting"), "actual interview route")
	story.finish_node()
	check(story.active_id == "I02" and not state.has_story("meeting"), "shared interview ending")
	story.finish_node()
	await notice("m_fushun_meet",true)
	await notice("m_hospital_med")
	var rows:=Quests.get_visible_quests(state)
	check(rows.size()==7 and not rows.back().done and rows.back().id=="m_hospital_med","hospital reserved")
	var scroll=desk._todo_rows_box.get_node("QuestScroll")
	var list=scroll.get_node("QuestList")
	check(list.get_node("m_hospital_med").get_index()<list.get_node("a_sell_material").get_index(),"pending first")
	check(list.size.y>scroll.size.y and scroll.get_v_scroll_bar().visible,"scroll available")
	verify_fit(list,scroll)
	await shot("urgent")
	scroll.scroll_vertical=2500
	await settle()
	await shot("history")
	check(state.save_current(path)==OK,"save flags")
	var restored=State.new()
	check(restored.load_cabin(path,Rail.STATIONS.keys()) and Quests.sync(restored).is_empty() and not Quests.has_unseen(restored),"no duplicate receipts on reload")
	var old=State.new()
	old.mark_story("independent")
	old.mark_story("sold")
	check(Quests.sync(old,false).is_empty() and Quests.sync(old).is_empty() and not Quests.has_unseen(old),"silent migration")
	state.mark_story("hospital_med_done")
	await notice("m_hospital_med",true)
	state.mark_story("hospital_med_done")
	check(toast.pending.is_empty() and toast.current.is_empty(),"no duplicate completions")
	home.restart_game()
	state.mark_story("independent",false)
	check(not home.state.has_story("independent") and not Quests.has_unseen(home.state) and toast.pending.is_empty(),"restart clears queue and disconnects old state")
	home.queue_free()
	await create_timer(.6).timeout
	await process_frame
	print("QUEST_END ",failures)
	quit(1 if failures else 0)

func verify_fit(list: Control,scroll: Control) -> void:
	check(list.size.x<=scroll.size.x,"list stays inside panel")
