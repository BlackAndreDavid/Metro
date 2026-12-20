extends Node
## Campaign events share Home's inventory and save. The view owns only presentation.
const View = preload("res://scripts/ui/dialogue_view.gd")
const DATA = "res://content/dialogue.json"
const PLAYER_LAYER = "ViewportContainer/Viewport/Root3840/CarriageWorld/PlayerLayer"
const Flags = preload("res://scripts/dialogue/story_conditions.gd")
var home
var state
var ui
var book: Dictionary
var p: Dictionary
var session: Dictionary = {}
var trip: Dictionary = {}
var last_page := ""
var last_station := ""
var guided_target := ""
var last_selected := ""
var pending: Array[String] = []
var elapsed := 0.0
var spot
var player
var paused_view: Control
var restore_mode := Node.PROCESS_MODE_INHERIT
var choices: Array = []
var zone = null
var trace := ""
var tutorial := false
var log_open := false
var suspended := {}
var seen_zones := {}
var early := {}
var active_id := ""
var enabled := false
var chat_contact := ""

func get_chat_log(cid: String) -> Array:
	var parser := JSON.new()
	if parser.parse(str(p.get("chat_history", "{}"))) != OK or not parser.data is Dictionary:
		return []
	return parser.data.get(cid, [])

func get_comm_balance() -> int:
	return int(p.get("balance", 0))

func get_added_contacts() -> Array:
	return ["心如止水"] if state.has_story("contact/xinru") or state.has_story("appointment") else []

func message_contact(data: Dictionary) -> String:
	return str(data.get("contact", "xinru" if active_id.begins_with("H06") else "xiao_a"))

func open_chat_contact(cid: String) -> void:
	if cid not in ["xiao_a","xinru"]: return
	chat_contact = cid
	state.mark_story("chat_opened/" + cid)
	if current().get("style") == "message" and message_contact(current()) == cid:
		show_current()
	else:
		home.view.sync_chat_view(cid, "done")

func select_chat_choice(index: int) -> void:
	if chat_contact.is_empty() or index < 0 or index >= choices.size(): return
	var option: Dictionary = choices[index]
	if not reason(option).is_empty() or not action(option.get("action",""),active_id): return
	finish_node(option.next)

func chat_action_resend() -> void:
	for index in choices.size():
		if choices[index].get("action") == "resend":
			select_chat_choice(index)
			return

func chat_action_add_contact(_name: String) -> void:
	state.mark_story("contact/xinru")
	for index in choices.size():
		if not choices[index].get("action", ""):
			select_chat_choice(index)
			return

func present_chat_line(data: Dictionary, index: int, who: String, text: String, is_player: bool) -> void:
	var cid := message_contact(data)
	chat_contact = cid
	var parser := JSON.new()
	var logs: Dictionary = {}
	if parser.parse(str(p.get("chat_history","{}"))) == OK and parser.data is Dictionary:
		logs = parser.data
	var entries: Array = logs.get(cid, [])
	var key := "%s/%s/%s" % [p.get("root",active_id),active_id,index]
	if not entries.any(func(item): return item.get("key") == key):
		entries.append({"key":key,"who":who,"text":text,"side":"self" if is_player else "other","failed":data.get("failed",false)})
	logs[cid] = entries
	p.chat_history = JSON.stringify(logs)
	ui.reset()
	choices = data.get("choices",[]).filter(func(option): return reason(option).is_empty())
	var waiting := "stream"
	var labels: Array = []
	if index == data.lines.size()-1 and not choices.is_empty():
		waiting = "choice"
		for option in choices: labels.append(option.label)
		if choices.size() == 1 and choices[0].get("action") == "resend": waiting = "resend"
		elif choices.size() == 1 and choices[0].label.contains("心如止水"): waiting = "add_contact"
	home.view.sync_chat_view(cid, waiting, labels)

func setup(owner_home) -> void:
	home = owner_home
	book = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	process_mode = Node.PROCESS_MODE_PAUSABLE
	ui = View.new()
	ui.name = "StoryView"
	ui.process_mode = Node.PROCESS_MODE_PAUSABLE
	home.add_child(ui)
	ui.advance.connect(advance)
	ui.skip.connect(skip_portrait_lines)
	ui.selected.connect(select)
	ui.named.connect(submit)
	bind_state()

func bind_state() -> void:
	if state and state.story_event.is_connected(notify): state.story_event.disconnect(notify)
	release_view()
	ui.reset()
	state = home.state
	p = state.story
	state.story_event.connect(notify)
	enabled = p.get("enabled",false)
	last_station = state.station
	last_page = ""
	guided_target = ""
	last_selected = ""
	session.clear()
	trip.clear()
	pending.clear()
	suspended.clear()
	early.clear()
	active_id = ""
	tutorial = false
	if book.nodes.has(p.get("node","")):
		active_id = p.node
		tutorial = p.get("lesson",false)
		session.restoring = true

func start() -> void:
	enabled = true
	p.enabled = true
	last_page = ""
	pending.clear()

func page() -> String:
	if is_instance_valid(home.map_scene) and home.map_scene.active: return "map"
	return home.screen

func current() -> Dictionary:
	return book.nodes.get(active_id,{})

func available() -> bool:
	return not is_instance_valid(home.active_overlay_ui) and not is_instance_valid(home.settings_panel) and state.game_over_reason.is_empty() and not is_instance_valid(home.vehicle_panel)

func matches(key: String) -> bool:
	match key:
		"tasks": return state.has_story("sold") and state.has_story("explored") and state.has_story("cell") and state.auto_repair_level >= 2
		"fudan": return state.station == "复旦大学"
		"fushun": return state.station == "抚顺路"
		"at_tongji": return state.station == "同济大学"
		"eligible": return is_instance_valid(home.surface_block) and home.surface_block.get("current_street") != null and home.surface_block.current_street.allow_momo_meeting
		"room": return not state.first_free_placement("suit_cell","bag").is_empty()
		"full": return not matches("room")
		"food": return not carry("ration").is_empty()
		"copper": return state.material_count("copper") > 0
		"light": return state.carried_tools().light
		"battery": return state.installed_charge > 0
		"charged": return state.has_story("charged") or state.car_power >= state.CAR_CAPACITY
		"moved","cell_used","pickup","shelter": return trip.get(key,false)
		"depart": return state.trip_active
		"return": return state.has_story("returned")
		"trade_closed","storage","back_map","siping","tongji","guoquan": return early.get(key,false)
		"computer","gear","skills","trade": return page() == key or early.get(key,false)
	if key.begins_with("station/"): return state.station == key.trim_prefix("station/")
	if key.begins_with("item/"): return state.material_count(key.trim_prefix("item/")) > 0
	return state.has_story(key)

func reason(rule: Dictionary) -> String:
	if not rule.get("enabled",true): return "手动停用"
	if rule.get("once",false) and state.has_story("done/" + rule.id): return "已经完成"
	if rule.has("cycle") and int(p.get("chat",0)) % 3 != int(rule.cycle): return "未轮到这一段"
	if rule.has("seconds") and elapsed < float(rule.seconds): return "地表时间不足"
	if rule.has("cooldown_days") and state.day - int(p.get("day/"+rule.id,-9999)) < rule.cooldown_days: return "冷却中"
	for key in rule.get("all",[]):
		if not matches(key): return "缺少 " + key
	for key in rule.get("none",[]):
		if matches(key): return "排除 " + key
	if not rule.get("any",[]).is_empty() and not rule.any.any(matches): return "任一条件未满足"
	if rule.has("conditions") and not Flags.matches(state,rule.conditions): return "数值或物品条件未满足"
	return ""

func choose_event(trigger: String) -> Dictionary:
	var best := {}
	for rule in book.events:
		if rule.trigger != trigger and trigger not in rule.get("also",[]): continue
		var why := reason(rule)
		if not why.is_empty():
			trace = rule.id + " · " + why
		elif best.is_empty() or rule.priority > best.priority:
			best = rule
	return best

func notify(kind: String) -> void:
	if not enabled: return
	if kind.begins_with("pickup/"):
		trip.pickup = true
		if kind=="pickup/suit_cell" and state.sheltered_ms>=0 and state.has_story("independent"): state.mark_story("cell")
		if kind in ["pickup/money","pickup/banknote"]: pending.append("money")
	if kind == "shelter":
		trip.shelter = true
		if state.has_story("independent"): state.mark_story("explored")
	if kind in ["depart","timeout","return"]:
		trip.clear()
		elapsed = 0
		seen_zones.clear()
		early.clear()
		if kind == "return": state.mark_story("returned")
		zone = null
		pending.clear()
		cancel()
	if kind not in pending: pending.append(kind)

func _process(delta: float) -> void:
	if not is_instance_valid(home.view): return
	if state != home.state: bind_state()
	var screen := page()
	ui.visible = screen not in ["rules","game_over"] and state.game_over_reason.is_empty() and not is_instance_valid(home.settings_panel)
	if not ui.visible: return
	var cabin = home.view.get_node_or_null("CabinArtwork") if screen == "cabin" else null
	var layer = cabin.get_node_or_null(PLAYER_LAYER) if cabin else null
	player = layer.get_node("Player") if layer else null
	spot = layer.get_node("Momo") if layer else null
	if spot:
		spot.update_range(player.position.x, state.has_story("resident"), available() and not ui.blocking and not cabin._auto_walking, p.get("钼钼","钼钼"))
		if ui.style == "portrait" and ui.panel:
			player.hide()
			spot.hide()
	if not enabled and active_id.is_empty(): return
	if screen != last_page:
		if last_page == "trade": early.trade_closed = true
		if last_page == "map": early.back_map = true
		if screen == "trade": early.erase("trade_closed")
		if screen == "map": last_selected = ""
		last_page = screen
		early[screen] = true
		if not pending.has(screen): pending.append(screen)
	if screen == "map": selected_station(home.map_scene.selected_station)
	if screen == "surface" and (home.view.get_node_or_null("ConfirmExtractOverlay") or home.view.get("pack_open")) and not ui.blocking:
		ui.hide()
		return
	if last_station != state.station:
		last_station = state.station
		notify("arrive")
	if is_instance_valid(home.active_overlay_ui):
		if home.active_overlay_ui.name in ["BagOverlay","LockerOverlay"]: early.storage = true
		ui.hide()
		return
	if session.has("restoring"):
		session.erase("restoring")
		show_current()
	if screen == "surface" and state.trip_active and is_instance_valid(home.surface_block):
		surface_tick(delta)
	if not available(): return
	if not pending.is_empty():
		dispatch()
	if active_id.is_empty() and screen == "cabin" and (state.has_story("independent") or state.has_story("appointment")):
		var rule := choose_event("cabin")
		if not rule.is_empty() and rule.get("once",false): begin(rule)
	if not active_id.is_empty():
		var n := current()
		var wait := str(n.get("wait",""))
		if not wait.is_empty() and matches(wait) and (p.get("waiting",false) or (wait not in ["light","battery","charged"] and early.get(wait,false))):
			finish_node()
		elif p.get("waiting",false):
			focus_target(n.get("focus",""),cabin)
		if ui.panel and ui.style == "radio":
			var feet := Vector2(440,552)
			if player:
				feet = player.get_global_transform_with_canvas().origin / 3.0
			elif screen == "surface" and is_instance_valid(home.surface_block) and home.surface_block.get("world_hero"):
				feet = home.surface_block.world_hero.get_global_transform_with_canvas().origin
			if screen in ["cabin","surface"]: ui.panel.follow(feet,screen=="surface")
			elif screen == "gear":
				# Keep both inventories and the equipment button clear.
				ui.panel.box.size.x = 306
				ui.panel.box.position = Vector2(481, 232)
			else:
				ui.panel.box.size.x = ui.panel.authored.size.x
				ui.panel.box.position = Vector2(276, 490)
	if log_open: show_debug()

func selected_station(station: String) -> void:
	if station.is_empty() or station == last_selected: return
	last_selected = station
	var keys := {"四平路":"siping","同济大学":"tongji","国权路":"guoquan"}
	if keys.has(station): early[keys[station]] = true

func focus_target(key: String,cabin) -> void:
	var target = null
	if key != "" and cabin:
		target = cabin.get_node_or_null("ViewportContainer/Viewport/Root3840/CarriageWorld/HitsLayer/Hit_"+key)
	elif key != "" and page() in ["gear","computer"]:
		target = home.view.find_child(key,true,false)
	var rect := Rect2()
	if target and target.is_visible_in_tree():
		rect = Rect2(target.get_global_rect().position / 3.0,target.size / 3.0)
	if cabin and rect.has_area() and guided_target != key and (rect.position.x < 0 or rect.end.x > 1280):
		cabin.pan_by((rect.get_center().x-640)*3.0)
		guided_target = key
	if page()=="map" and home.map_scene.rail_map:
		var station: String = {"siping":"四平路","tongji":"同济大学","guoquan":"国权路","at_tongji":"同济大学"}.get(current().get("wait",""),"")
		var rail = home.map_scene.rail_map
		if rail.stations_meta.has(station):
			var coords: Array = rail.stations_meta[station].center
			var center: Vector2 = rail.map_world.get_global_transform_with_canvas() * Vector2(coords[0],coords[1])
			rect = Rect2(center-Vector2(28,28),Vector2(56,56))
	ui.highlight(rect)

func surface_tick(delta: float) -> void:
	var surface = home.surface_block
	var x: float = surface.player_x
	if not trip.has("x"): trip.x = x
	if absf(x-trip.x)>4: trip.moved = true
	if ui.blocking or not available() or home.view.get_node_or_null("ConfirmExtractOverlay") or home.view.get("pack_open"): return
	if state.sheltered_ms < 0: elapsed += delta
	if state.has_story("resident") and not state.has_story("done/F01") and active_id.is_empty() and not choose_event("timer").is_empty():
		notify("timer")
	if p.get("organize",false) and state.sheltered_ms >= 0:
		p.erase("organize")
		show_current()
	zone = null
	for marker in get_tree().get_nodes_in_group("metro_story_zones"):
		if not marker.is_visible_in_tree() or not surface.is_ancestor_of(marker): continue
		if absf(x-marker.position.x)>marker.radius:
			seen_zones.erase(marker)
			continue
		zone = marker
		if not marker.require_interact and not seen_zones.has(marker):
			seen_zones[marker] = true
			notify(marker.event_name)

func dispatch() -> void:
	var selected := {}
	var source := ""
	for trigger in pending.duplicate():
		if trigger in ["cabin","gear","computer","trade","map","skills","surface"] and trigger != page():
			pending.erase(trigger)
			continue
		if trigger == "shelter" and state.sheltered_ms < 0:
			pending.erase(trigger)
			continue
		var rule := choose_event(trigger)
		if rule.is_empty():
			pending.erase(trigger)
			continue
		if selected.is_empty() or selected.priority < rule.priority:
			selected = rule
			source = trigger
	if selected.is_empty(): return
	if not active_id.is_empty():
		if source == "shelter" and tutorial and active_id in ["A09","A10"] and not ui.blocking: pass
		elif selected.priority < 60 or ui.blocking: return
	pending.erase(source)
	begin(selected)

func begin(rule: Dictionary) -> void:
	if not book.nodes.has(rule.id): return
	cancel()
	p.root = rule.id
	tutorial = rule.id[0] in ["A","B"]
	p.lesson = tutorial
	trace = "触发 " + rule.id
	goto_node(rule.id)

func goto_node(id: String) -> void:
	if not book.nodes.has(id):
		push_warning("剧情节点不存在 " + id)
		cancel()
		return
	active_id = id
	guided_target = ""
	if id=="B11": early.erase("trade_closed")
	p.node = id
	p.line = 0
	p.waiting = false
	if not action(current().get("action",""),id): return
	show_current()

func show_current() -> void:
	var data := current()
	if data.is_empty(): return
	if p.get("waiting",false):
		release_view()
		ui.reset()
		ui.guide(data.get("guide",""))
		return
	var lines: Array = data.lines
	var index := clampi(int(p.get("line",0)),0,lines.size()-1)
	present_line(data, index)
	if ui.blocking:
		home.set_story_settings_hidden(true)
		if not paused_view:
			paused_view = home.view
			restore_mode = paused_view.process_mode
			paused_view.process_mode = Node.PROCESS_MODE_DISABLED
		state.story_pause(true)
		if ui.style == "portrait" and is_instance_valid(player):
			player.hide()
			if is_instance_valid(spot): spot.hide()
	else: release_view()

func present_line(data: Dictionary, index: int) -> void:
	var sentence: Variant = data.lines[index]
	var entry := data.duplicate()
	var speaker := ""
	var text := ""
	var is_player := false
	if sentence is Dictionary:
		var character_id := str(sentence.character)
		var character: Dictionary = book.get("characters", {}).get(character_id, {})
		speaker = "" if character_id == "narrator" else character.get("name", character_id)
		text = sentence.text
		is_player = character_id == "player"
		if not entry.has("texture"):
			entry.texture = character.get("portrait", "")
		entry.merge(sentence.get("presentation", {}), true)
		var animations: Dictionary = character.get("animations", {})
		var animation_name: String = entry.get("animation", character.get("default_animation", ""))
		entry.character_animation = animations.get(animation_name, {})
		if not entry.has("show_portrait"):
			entry.show_portrait = not str(entry.texture).is_empty() or not entry.character_animation.is_empty()
	else:
		var parts := str(sentence).split("｜", true, 1)
		speaker = parts[0] if parts.size() > 1 else ""
		text = parts[-1]
		is_player = speaker in ["你", "主角", "{阿锈}"]
		entry.merge(data.get("overrides", {}).get(str(index), {}), true)
	if not entry.has("speed"): entry.speed = book.charactersPerSecond
	if entry.style == "radio" and not entry.has("auto"): entry.auto = book.autoSeconds
	var who := str(p["阿锈"]) if is_player and p.has("阿锈") else resolve(speaker)
	if entry.style == "message" and page() == "computer" and home.view.has_method("sync_chat_view"):
		release_view()
		present_chat_line(data, index, who, resolve(text), is_player)
		return
	ui.show_line(entry, who, resolve(text), is_player)

func skip_portrait_lines() -> void:
	var data := current()
	if data.is_empty() or ui.style != "portrait" or not ui.panel or ui.controls.visible:
		return
	p.line = data.lines.size() - 1
	if data.has("choices") or data.has("input"):
		show_current()
	advance()

func resolve(text: String) -> String:
	return text.replace("{钼钼}",p.get("钼钼","钼钼")).replace("{阿锈}",p.get("阿锈","阿锈")).replace("{站点}",state.station)

func advance() -> void:
	var data := current()
	if data.is_empty() or p.get("waiting",false) or ui.controls.visible: return
	if int(p.line)+1 < data.lines.size():
		p.line = int(p.line)+1
		show_current()
	elif data.has("choices") or data.has("input"):
		choices = data.get("choices",[]).filter(func(opt): return reason(opt).is_empty())
		if data.style == "message" and page() == "computer":
			show_current()
			return
		ui.options(choices,data.get("input",""))
	elif data.has("wait") and not matches(data.wait):
		p.waiting = true
		show_current()
	else: finish_node()

func select(index: int) -> void:
	if current().get("style") == "message" and page() == "computer":
		select_chat_choice(index)
		return
	if index < 0 or index >= choices.size() or not ui.controls.visible: return
	var opt: Dictionary = choices[index]
	if not reason(opt).is_empty(): return
	if not action(opt.get("action",""),active_id): return
	finish_node(opt.next)

func submit(value: String) -> void:
	if not current().has("input") or value.strip_edges().is_empty(): return
	p[current().input] = value.strip_edges().left(8)
	finish_node()

func finish_node(target := "") -> void:
	var data := current()
	for flag in data.get("set",[]): state.mark_story(flag)
	for flag in data.get("clear",[]): state.mark_story(flag,false)
	if target.is_empty():
		target = data.get("next","")
		for branch in data.get("branches",[]):
			if reason(branch).is_empty():
				target = branch.next
				break
	if not target.is_empty():
		goto_node(target)
		return
	var id := str(p.get("root",active_id))
	state.mark_story("done/"+id)
	p["day/"+id] = state.day
	var was_chat := id in ["E01","E02","E03"]
	if was_chat: p.chat = (int(p.get("chat",0))+1) % 3
	cancel()
	if was_chat: resume_prior()
	if id == "G04" and page()=="computer": home.view.setup(state)

func carry(kind: String) -> Dictionary:
	for item in state.inventory + state.pocket:
		if item.kind == kind: return item
	return {}

func consume(kind: String) -> bool:
	var item := carry(kind)
	if item.is_empty(): return false
	if item in state.inventory: state.inventory.erase(item)
	else: state.pocket.erase(item)
	if state.trip_active: home.update_surface_pack(false)
	return true

func action(op: String, id: String) -> bool:
	if op.is_empty(): return true
	var token := "effect/"+id+"/"+op
	if op != "give_demo_cell" and state.has_story(token): return true
	if op=="give_demo_cell" and trip.get("provided",false): return true
	match op:
		"give_demo_cell":
			trip.provided = true
			if not state.add_supply("suit_cell","bag"): trip.free_cell = true
			home.update_surface_pack(false)
		"use_gift","take_cell":
			if op == "take_cell" and not state.add_supply("suit_cell","bag"): return false
			if op == "use_gift": refill()
			state.mark_story("cell")
			home.update_surface_pack(false)
		"organize":
			release_view()
			ui.reset()
			p.organize = true
			home.view.set_pack_open(true)
			return false
		"feed":
			if not consume("ration"): return false
		"credit": p.balance = int(p.get("balance",0))+1
		"resend":
			if int(p.get("balance",0)) < 1: return false
			p.balance = int(p.balance)-1
		_: return false
	state.mark_story(token)
	return true

func refill() -> void:
	if state.sheltered_ms >= 0: state.sheltered_ms = state.trip_limit()*1000
	else: state.trip_deadline_ms = Time.get_ticks_msec()+state.trip_limit()*1000
	trip.cell_used = true

func release_view() -> void:
	if is_instance_valid(paused_view): paused_view.process_mode = restore_mode
	paused_view = null
	home.set_story_settings_hidden(false)
	if is_instance_valid(player): player.show()
	if state: state.story_pause(false)

func cancel() -> void:
	release_view()
	ui.reset()
	for key in ["node","root","line","waiting","lesson","organize"]: p.erase(key)
	active_id = ""
	chat_contact = ""
	tutorial = false
	choices = []

func skip_tutorial() -> void:
	if not tutorial: return
	cancel()
	pending.clear()
	state.mark_story("independent")
	state.mark_story("done/A01")

func resume_prior() -> void:
	if suspended.is_empty(): return
	p.merge(suspended,true)
	active_id = p.node
	tutorial = p.get("lesson",false)
	suspended.clear()
	show_current()

func talk() -> bool:
	if not is_instance_valid(spot) or not spot.nearby or not available() or ui.blocking or page()!="cabin": return false
	if not active_id.is_empty():
		for key in ["node","root","line","waiting","lesson"]:
			if p.has(key): suspended[key] = p[key]
	var event := choose_event(spot.event_name)
	if event.is_empty(): return false
	begin(event)
	return true

func start_character_encounter(id: String) -> bool:
	if ui.blocking or not active_id.is_empty() or not available():
		return false
	var rule := choose_event("character/" + id)
	if rule.is_empty():
		return false
	begin(rule)
	return true

func handle(ev: InputEvent) -> bool:
	if not ui.visible or not ev is InputEventKey or not ev.pressed or ev.echo: return false
	var key: int = ev.keycode if ev.keycode else ev.physical_keycode
	if key == KEY_F8:
		log_open = not log_open
		show_debug()
		return true
	if key == KEY_F7 and page()=="cabin" and not ui.blocking and available():
		if not enabled: start()
		if active_id.is_empty(): begin({"id":"A01"})
		return true
	if key == KEY_E and talk(): return true
	if key == KEY_E and state.trip_active and is_instance_valid(zone) and zone.require_interact and not ui.blocking and not home.view.get("pack_open") and not choose_event(zone.event_name).is_empty():
		notify(zone.event_name)
		return true
	if key == KEY_C and state.trip_active and not ui.blocking and available() and not home.view.get("pack_open"):
		if trip.get("free_cell",false) or consume("suit_cell"):
			trip.free_cell = false
			refill()
			return true
	if not ui.panel: return false
	if ui.controls.visible and is_instance_valid(ui.line_edit): return false
	if key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		ui.proceed()
		return true
	if key == KEY_ESCAPE and p.get("root","") in ["E01","E02","E03"]:
		cancel()
		resume_prior()
		return true
	return ui.blocking

func show_debug() -> void:
	var debug = ui.root.get_node_or_null("StoryDebug")
	if not debug:
		debug = Label.new()
		debug.name = "StoryDebug"
		debug.position = Vector2(12,94)
		debug.add_theme_stylebox_override("normal",ui._box(ui.Ink))
		debug.add_theme_font_size_override("font_size",17)
		debug.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.root.add_child(debug)
	debug.visible = log_open
	if not log_open: return
	var out := ["F8  剧情检查     F7  开场","%s / %s   %.1f 秒" % [page(),state.station,elapsed],active_id + "  " + str(current().get("title","")), "正在等待  " + str(current().get("wait","—")),trace]
	for rule in book.events:
		if rule.id in ["D02","F01","G01","I01"]:
			var why := reason(rule)
			out.append(rule.id+"   "+("条件已齐，等待 "+rule.trigger if why.is_empty() else why))
	debug.text = "\n".join(out)
