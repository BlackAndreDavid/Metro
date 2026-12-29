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
		if d.active_id != id or d.ui.controls.visible: return
		if d.current().get("style") == "message" and d.page() == "computer":
			if not home.view.is_chat_open() or not d.choices.is_empty(): return
		elif not d.ui.panel: return
		d.advance()

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event,true)

func click(point: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)

func desktop_click(control: Control) -> void:
	click(control.get_global_rect().get_center() / 3.0)

func run() -> void:
	root.size = Vector2i(1280,720)
	home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen=="rules": home.dismiss_rules()
	s=home.state
	d=home.story
	d.start()
	await tick(3)
	check(d.active_id=="A01" and not d.ui.blocking,"Opening is a walking call")
	check(not d.spot.visible and not d.spot.nearby and d.choose_event("momo").is_empty(), "empty seat before meeting")
	d.player.position.x = d.spot.position.x - 220
	await tick()
	key(KEY_E)
	await tick()
	check(d.active_id == "A01" and not d.spot.nearby and not d.spot.get_node("Prompt").visible, "E at the empty seat cannot bypass the story")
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
	check(not page.has_node("StoryLight"), "no auto-equip button")
	flush("A05")
	check(s.story.waiting and d.active_id=="A05","wait for equipment")
	var lamp: Dictionary = s.locker.filter(func(e):return e.kind=="flashlight")[0]
	var battery: Dictionary = s.inventory.filter(func(e):return e.kind=="aaa")[0]
	var prep = home.gear_page()
	prep._on_drop({"source":"locker","id":lamp.id},"pocket",Vector2i.ZERO)
	await tick()
	check(s.carried_tools().light and d.active_id=="A06","equip from the locker")
	flush("A06")
	await tick()
	check(d.active_id=="A06" and s.story.waiting and not home.battery_panel.visible,"wait for a real battery")
	page.get_node("WeaponsGrid").item_clicked.emit("pocket",lamp)
	await tick()
	check(home.battery_panel.visible and d.ui.frame.visible, "guide tracks the opened slot")
	prep._on_drop({"source":"bag","id":battery.id},"battery",Vector2i.ZERO)
	await tick()
	check(s.installed_charge==100 and d.active_id=="A07","charged cell installed")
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
	var surface = home.surface_block
	var street = surface.current_street
	var garage = street.get_node("Middle/地库")
	var child = garage.get_node("Middle/钼钼")
	surface.player_x = street.get_node("Middle/地库入口").position.x
	key(KEY_E)
	await tick()
	check(d.active_id != "D02" and s.has_story("explored") and child.is_visible_in_tree() and not surface.in_reach(child), "shelter shows a child out of reach without starting the encounter")
	var tag: Label = child.get_node("NameTag")
	var art: Sprite2D = child.get_node("Art")
	var bounds: Rect2 = art.transform * art.get_rect()
	check(tag.is_visible_in_tree() and tag.text == "【？？？】" and tag.get_rect().end.y < bounds.position.y, "the unnamed child is marked above her head before approach")
	check(not d.start_character_encounter("momo") and tag.visible, "no conversation from out of reach")
	surface.player_x = street.to_local(child.global_position).x + 78
	surface.update_interaction_visuals()
	check(child.outline == null and child not in surface.outlined_pieces and surface.interaction().get("piece") == child and home.surface_prompt.text == "[E] 交谈", "only an E prompt, no outline or repeated name")
	key(KEY_E)
	await tick()
	check(d.active_id=="D02" and d.ui.blocking and not home.view.can_process(),"E starts first meeting in the garage")
	check(not tag.visible, "only the dialogue nameplate remains during conversation")
	click(d.ui.panel.get_node("TextBox/Skip").get_global_rect().get_center())
	check(d.ui.controls.visible and d.choices.size() == 2,"skip keeps the segment's required choice")
	d.select(1)
	check(d._resting_portrait("unknown").ends_with("momo_portrait.png") and d._resting_portrait("momo")==d._resting_portrait("unknown"), "same child portrait before and after naming")
	d.advance()
	check(not d.ui.panel.get_node("TextBox/Speaker").visible and d.ui.words.text.contains("比划"), "gesture has no speaker")
	d.advance()
	check(d.ui.panel.get_node("TextBox/Speaker").visible and d.ui.words.text.begins_with("你滴"), "spoken line restores speaker")
	flush("D03")
	flush("D04")
	d.select(0)
	check(s.has_story("cell"),"cell recorded")
	flush("D05")
	flush("D07")
	flush("D08")
	check(s.has_story("companion") and not s.has_story("resident"),"companion distinct from resident")
	check(not child.visible and not tag.is_visible_in_tree() and surface.interaction().get("piece") != child and "交谈" not in home.surface_prompt.text, "child and prompts leave the stool after accepting")
	surface.player_x = street.to_local(garage.get_node("Middle/地库出口").global_position).x
	key(KEY_E)
	check(surface.active_garage == null, "can exit the garage after meeting")
	s.trip_deadline_ms=Time.get_ticks_msec()-10
	home.check_trip_timeout()
	await tick()
	check(d.active_id=="D10","two rescued")
	check(not d.spot.visible and not d.spot.nearby, "rescue precedes cabin move-in")
	flush("D10")
	flush("D11")
	flush("D12")
	d.submit("小满")
	flush("D13")
	d.submit("青梨")
	flush("D14")
	await tick()
	check(s.has_story("resident") and d.resolve("{钼钼}和{阿锈}")=="小满和青梨","naming")
	var spot=d.spot
	var hero=d.player
	var body = spot.get_node("Body")
	var glow = spot.get_node("Glow")
	hero.position.x = spot.position.x - spot.talk_distance - 100
	await tick()
	check(body is Sprite2D and body.texture != null and body.is_visible_in_tree() and not glow.visible,"seated character visible without highlight")
	check(not spot.nearby,"out of range")
	hero.position.x=spot.position.x-220
	await tick()
	check(spot.nearby and glow.visible and glow is Sprite2D and glow.texture == body.texture
		and glow.transform == body.transform and glow.offset == body.offset,"nearby outline follows the seated sprite")
	key(KEY_E)
	await tick()
	check(d.active_id=="E01" and d.ui.blocking and not hero.visible,"E opens portrait")
	var box: TextureRect = d.ui.panel.get_node("TextBox")
	var portrait: TextureRect = d.ui.panel.get_node("Portrait")
	var nameplate: Control = box.get_node("Speaker")
	var settings: Control = home.view.get_node("CabinArtwork")._settings_btn
	check(not settings.visible and not home.view.can_process(),"portrait hides settings and blocks cabin")
	var npc: TextureRect = d.ui.panel.get_node("NpcPortrait")
	check(portrait.z_index < box.z_index and npc.z_index < box.z_index and portrait.get_rect().intersects(box.get_rect())
		and npc.get_rect().intersects(box.get_rect()), "both portraits sit behind the dialogue")
	check(portrait.visible and npc.visible and not portrait.flip_h and not npc.flip_h
		and npc.get_rect().end.x < 640 and portrait.position.x > 640, "right player and left NPC appear together")
	check(portrait.modulate == Color.WHITE and npc.modulate.r < 1 and npc.texture.get_size() == Vector2(555, 2282),
		"opening line lights player and uses the full child image")
	check(is_equal_approx(npc.position.y, 156.0) and npc.get_rect().end.y >= 720.0 and npc.size.x < 230.0,
		"child is smaller and lower, extending behind the dialogue to the screen edge")
	check(portrait.texture.get_size() == Vector2(1142, 3066) and is_equal_approx(portrait.position.y, 46.0)
		and portrait.get_rect().end.y >= 720.0, "full player art preserves on-screen height")
	var player_rect := portrait.get_rect()
	var npc_rect := npc.get_rect()
	d.present_line(d.book.nodes.E01, 1)
	portrait = d.ui.panel.get_node("Portrait")
	npc = d.ui.panel.get_node("NpcPortrait")
	check(portrait.modulate.r < 1 and npc.modulate == Color.WHITE and portrait.get_rect() == player_rect
		and npc.get_rect() == npc_rect, "reply only changes speaker brightness")
	d.present_line(d.book.nodes.D02, 0)
	check(d.ui.panel.get_node("NpcPortrait").texture == npc.texture and d.ui.panel.get_node("Portrait").visible,
		"unknown child uses the same stand-in as the named resident")
	d.present_line(d.book.nodes.D06, 0)
	check(d.ui.panel.get_node("NpcPortrait").visible, "single-speaker follow-up keeps its partner")
	d.present_line({"style":"portrait","presentation":{"with_portrait":{"portrait_scale":0.8,"npc_scale":1.1,"npc_x":92}},
		"lines":[{"character":"momo","text":"测试","presentation":{"scale":0.9}}]}, 0)
	portrait = d.ui.panel.get_node("Portrait")
	npc = d.ui.panel.get_node("NpcPortrait")
	check(is_equal_approx(portrait.size.x / player_rect.size.x, 0.8 / 0.9)
		and is_equal_approx(npc.size.x / npc_rect.size.x, 1.1 * 0.9 / 0.72), "two slot scales combine with speaker override")
	check(is_equal_approx(npc.position.x, 92.0) and portrait.get_rect().end.y > 720.0,
		"manual placement and zoom keep the complete art behind the dialogue")
	d.show_current()
	box = d.ui.panel.get_node("TextBox")
	nameplate = box.get_node("Speaker")
	check(nameplate.position.x == d.ui.words.position.x and nameplate.get_rect().end.y < d.ui.words.position.y,"name above and aligned with subtitle")
	var with_box := box.get_rect()
	d.ui.show_line({"style":"portrait","speed":0},"旁白","旁白测试",false)
	await tick()
	var narrator_box: TextureRect = d.ui.panel.get_node("TextBox")
	check(with_box.size.x == narrator_box.size.x and with_box.position.x < narrator_box.position.x,"portrait box shifts left at equal width")
	check(not d.ui.panel.get_node("Portrait").visible and not d.ui.panel.get_node("NpcPortrait").visible and not narrator_box.get_node("Speaker").visible,"narration hides name and portrait")
	d.book.characters["review_character"] = {"name":"新角色","portrait":"res://assets/textures/ui_shop/mainchr.png"}
	d.present_line({"style":"portrait","lines":[{"character":"review_character","text":"上行 | 保留符号\n下行仍属同一句","presentation":{"font_size":38}}]}, 0)
	check(d.ui.speaker.text == "新角色" and d.ui.panel.get_node("NpcPortrait").visible and d.ui.words.get_theme_font_size("font_size") == 38,
		"a line resolves its linked character, portrait and local presentation")
	check(d.ui.words.text == "上行 | 保留符号\n下行仍属同一句", "structured line preserves pipes and newlines in the text")
	d.book.characters.review_character.animations = {"idle":{"fps":4,"frames":[
		"res://assets/textures/ui_shop/mainchr.png","res://assets/textures/ui_carriage/mainchr.png"
	]}}
	d.present_line({"style":"portrait","lines":[{"character":"review_character","text":"动画测试","presentation":{"animation":"idle"}}]}, 0)
	var first_frame: Texture2D = d.ui.panel.get_node("NpcPortrait").texture
	d.ui._process(0.26)
	check(d.ui.panel.get_node("NpcPortrait").texture != first_frame,"linked character animation advances in the live dialogue view")
	d.show_current()
	await tick()
	click(Vector2(40,40))
	check(d.ui.finished and s.story.line == 0,"screen click reveals the line")
	click(Vector2(40,40))
	check(s.story.line == 1,"screen click advances the line")
	click(d.ui.panel.get_node("TextBox/Skip").get_global_rect().get_center())
	await tick()
	check(d.active_id.is_empty() and hero.visible and settings.visible and s.has_story("resident"),"skip restores the cabin and settings")
	key(KEY_E)
	check(d.active_id=="E02","chat rotation")
	key(KEY_ESCAPE)
	await tick()
	check(d.active_id.is_empty() and not d.ui.blocking,"close and restore")
	var clone=home.State.new()
	var payload=JSON.parse_string(JSON.stringify(s.save_data()))
	check(clone.load_data(payload,home.Rail.STATIONS.keys()) and clone.story.get("钼钼")=="小满","save/load")
	home.use_hotspot("gear")
	await tick()
	flush("E04")
	home.confirm_departure()
	await tick()
	surface = home.surface_block
	surface.player_x = surface.current_street.get_node("Middle/地库入口").position.x
	key(KEY_E)
	await tick()
	check(surface.active_garage != null and not surface.active_garage.get_node("Middle/钼钼").visible and d.active_id.is_empty(), "resident does not reappear in another garage")
	surface.player_x = surface.current_street.to_local(surface.active_garage.get_node("Middle/地库出口").global_position).x
	key(KEY_E)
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
	check(d.ui.speaker.text == "小A" and d.ui.panel.get_node("Portrait").visible
		and not d.ui.panel.get_node("NpcPortrait").visible, "XiaoA speaks offscreen while the player stays visible")
	d.advance()
	check(d.ui.panel.get_node("Portrait").visible and not d.ui.panel.get_node("NpcPortrait").visible,
		"player reply keeps XiaoA offscreen")
	flush("G01")
	home.show_computer()
	await tick()
	home.view._toggle_contact()
	await tick()
	check(d.active_id=="G04","install")
	flush("G04")
	await tick()
	check(d.active_id.is_empty() and s.has_story("online") and not s.has_story("chat_opened/xiao_a"), "G04 waits for contact selection")
	var desktop = home.view.get_node("DesktopViewportContainer/DesktopViewport/Root3840")
	var icon = desktop.get_node("ContactIconBtn")
	var panel = desktop.get_node("ContactPanel")
	var chat = panel.get_node("ChatView")
	var footer = chat.get_node("ChatFooter/FooterActionBtn")
	check(icon.get_node("ContactUnread").visible, "unread dot after install")
	desktop_click(icon)
	await tick()
	check(panel.visible and panel.get_node("UnreadLabel").text == "有 1 条消息未读", "XiaoA unread in contacts")
	desktop_click(panel.get_node("ContactRows/ContactRow_0"))
	await tick()
	check(d.active_id == "H01" and home.view.is_chat_open() and not d.ui.panel and not icon.get_node("ContactUnread").visible, "XiaoA opens inline and clears unread dot")
	key(KEY_SPACE)
	check(s.story.get("line") == 1, "space advances visible chat only")
	flush("H01")
	check(d.active_id == "H02" and int(s.story.get("balance", 0)) == 0 and d.get_chat_log("xiao_a")[8].failed, "failed bubble before recharge")
	flush("H02")
	await tick()
	check(s.story.get("balance") == 1 and footer.text == "重新发送", "credit at recharge notice")
	desktop_click(chat.get_node("ChatBackBtn"))
	await tick()
	key(KEY_SPACE)
	check(d.active_id.is_empty() and not home.view.is_chat_open() and s.story.balance == 1, "leaving chat suspends it")
	desktop_click(panel.get_node("ContactRows/ContactRow_0"))
	await tick()
	check(d.active_id == "H02" and s.story.balance == 1 and d.get_chat_log("xiao_a").size() == 15, "reopen without duplicate credit")
	desktop_click(footer)
	await tick()
	check(d.active_id == "H04" and s.story.balance == 0 and d.get_chat_log("xiao_a")[8].resent, "resend costs one and clears failed state")
	flush("H04")
	await tick(4)
	var add_btn = chat.find_child("AddContactCardBtn", true, false)
	check(is_instance_valid(add_btn) and not add_btn.disabled, "recommended contact card")
	if is_instance_valid(add_btn): desktop_click(add_btn)
	await tick()
	check(d.active_id == "H06" and s.has_story("contact/xinru") and chat.get_node("ChatTitle").text == "心如止水", "adding opens the commission chat")
	flush("H06")
	await tick()
	check(s.has_story("appointment") and s.story.balance == 0 and home.view._todo_items.any(
		func(task): return task.id == "m_fushun_meet" and task.title.contains("抚顺路") and not task.done
	), "appointment and todo")
	clone = home.State.new()
	check(clone.load_data(JSON.parse_string(JSON.stringify(s.save_data())), home.Rail.STATIONS.keys()), "chat save accepted")
	home.state = clone
	s = clone
	d.bind_state()
	home.show_computer()
	await tick()
	home.view._toggle_contact()
	home.view._on_select_contact(0)
	await tick()
	check(d.active_id.is_empty() and s.story.balance == 0 and d.get_chat_log("xiao_a").size() == 50 and d.get_chat_log("xinru").size() == 10, "read-only history for both contacts after reload")
	s.station = "抚顺路"
	home.view._chat_view.get_node("ChatFooter/FooterActionBtn").pressed.emit()
	await tick()
	check(d.active_id == "I01", "closing messages at Fushun triggers I01")
	flush("I01")
	check(not s.has_story("meeting") and d.active_id == "I01-A", "shared intro grants no permit")
	flush("I01-A")
	check(not s.has_story("meeting") and d.active_id == "I02", "branch grants no permit")
	flush("I02")
	home.show_cabin()
	await tick()
	check(s.has_story("meeting") and d.active_id.is_empty(),"no duplicate meeting")
	home.queue_free()
	await tick()
	print("DIALOGUE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
