extends Node
## Campaign events share Home's inventory and save. The view owns only presentation.
const View = preload("res://scripts/ui/dialogue_view.gd")
const DATA = "res://content/dialogue.json"
const PLAYER_LAYER = "ViewportContainer/Viewport/Root3840/CarriageWorld/PlayerLayer"
const Flags = preload("res://scripts/commerce/customer_dialogue.gd")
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

func setup(owner_home) -> void:
	home = owner_home
	book = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	process_mode = Node.PROCESS_MODE_PAUSABLE
	ui = View.new()
	ui.name = "StoryView"
	ui.process_mode = Node.PROCESS_MODE_PAUSABLE
	home.add_child(ui)
	ui.advance.connect(advance)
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
	elif screen == "computer" and state.has_story("online") and not state.has_story("chat_opened/xiao_a"):
		if is_instance_valid(home.view) and home.view.has_method("is_contact_open"):
			if not home.view.is_contact_open():
				ui.guide("点击桌面「联系人」，查看小A的消息")
				focus_target("ContactIconBtn", cabin)
			else:
				ui.guide("点击「小A」，开始聊天")
				focus_target("ContactRow_0", cabin)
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
	var line_op: String = str(data.get("line_actions",{}).get(str(index),""))
	if not line_op.is_empty():
		action(line_op, active_id)
	var parts := str(lines[index]).split("｜",true,1)
	var entry := data.duplicate()
	var line_options: Dictionary = data.get("overrides",{}).get(str(index),{})
	entry.merge(line_options,true)
	if not entry.has("speed"): entry.speed = book.charactersPerSecond
	if entry.style == "radio" and not entry.has("auto"): entry.auto = book.autoSeconds
	var is_player := parts[0] in ["你", "主角", "{阿锈}"]
	var who := resolve(parts[0])
	if who == "你" and p.has("阿锈"): who = p["阿锈"]
	if entry.style == "message":
		_append_chat_line(active_id, data, index, who, resolve(parts[1] if parts.size()>1 else parts[0]), is_player)
		if page() == "computer" and is_instance_valid(home.view) and home.view.has_method("sync_chat_view"):
			release_view()
			ui.reset()
			var cid := str(data.get("contact", "xiao_a"))
			var waiting_mode := "stream"
			var labels: Array[String] = []
			if index + 1 >= lines.size() and data.has("choices"):
				var avail_choices: Array = data.get("choices",[]).filter(func(opt): return reason(opt).is_empty())
				choices = avail_choices
				for opt in avail_choices:
					labels.append(str(opt.label))
				if active_id == "H02": waiting_mode = "resend"
				elif active_id == "H04": waiting_mode = "add_contact"
			var highlight_bal := (active_id == "H02" and line_op == "credit")
			home.view.sync_chat_view(cid, waiting_mode, labels, highlight_bal)
			return
	ui.show_line(entry,who,resolve(parts[1] if parts.size()>1 else parts[0]),is_player)
	if ui.blocking:
		if not paused_view:
			paused_view = home.view
			restore_mode = paused_view.process_mode
			paused_view.process_mode = Node.PROCESS_MODE_DISABLED
		state.story_pause(true)
		if ui.style == "portrait" and is_instance_valid(player):
			player.hide()
			if is_instance_valid(spot): spot.hide()
	else: release_view()

func _append_chat_line(node_id: String, data: Dictionary, line_index: int, who: String, text: String, is_player: bool) -> void:
	if not p.has("chat_logs") or typeof(p.chat_logs) != TYPE_DICTIONARY:
		p.chat_logs = {}
	var cid := str(data.get("contact", "xiao_a"))
	if not p.chat_logs.has(cid) or typeof(p.chat_logs[cid]) != TYPE_ARRAY:
		p.chat_logs[cid] = []
	var log_arr: Array = p.chat_logs[cid]
	for item in log_arr:
		if item is Dictionary and str(item.get("node","")) == node_id and int(item.get("line",-1)) == line_index:
			return
	var card_map: Dictionary = data.get("card_lines", {})
	var failed_list: Array = data.get("failed_lines", [])
	var is_failed: bool = failed_list.any(func(v): return int(v) == line_index) and not state.has_story("effect/H02/resend")
	var rec := {
		"node": node_id,
		"line": line_index,
		"who": who,
		"text": text,
		"failed": is_failed,
		"resent": false,
	}
	if card_map.has(str(line_index)):
		rec.kind = "card"
		rec.side = "sys"
		rec.card_name = str(card_map[str(line_index)])
	elif who == "系统":
		rec.kind = "sys"
		rec.side = "sys"
	else:
		rec.kind = "msg"
		rec.side = "self" if is_player else "other"
	log_arr.append(rec)

func _mark_chat_resent(cid: String) -> void:
	if not p.has("chat_logs") or not p.chat_logs.has(cid): return
	for item in p.chat_logs[cid]:
		if item is Dictionary and bool(item.get("failed", false)):
			item.failed = false
			item.resent = true

func get_chat_log(cid: String) -> Array:
	if p.has("chat_logs") and p.chat_logs.has(cid) and typeof(p.chat_logs[cid]) == TYPE_ARRAY:
		return p.chat_logs[cid]
	return []

func get_comm_balance() -> int:
	return int(p.get("balance", 0))

func get_added_contacts() -> Array[String]:
	var out: Array[String] = []
	if state.has_story("contact/xinru") or state.has_story("appointment"):
		out.append("心如止水")
	return out

func open_chat_contact(cid: String) -> void:
	if cid == "xiao_a":
		state.mark_story("chat_opened/xiao_a")
		ui.reset()
		if active_id in ["H01", "H02", "H04"]:
			show_current()
			return
		if not state.has_story("done/H01") and not state.has_story("appointment"):
			begin({"id": "H01"})
			return
		if is_instance_valid(home.view) and home.view.has_method("sync_chat_view"):
			home.view.sync_chat_view("xiao_a", "done", [], false)
	elif cid == "xinru":
		state.mark_story("chat_opened/xinru")
		ui.reset()
		if active_id == "H06":
			show_current()
			return
		if not state.has_story("appointment"):
			begin({"id": "H06"})
			return
		if is_instance_valid(home.view) and home.view.has_method("sync_chat_view"):
			home.view.sync_chat_view("xinru", "done", [], false)

func chat_action_add_contact(contact_name: String) -> void:
	if contact_name == "心如止水":
		state.mark_story("contact/xinru")
		state.mark_story("chat_opened/xinru")
		if active_id == "H04":
			choices = current().get("choices",[]).filter(func(opt): return reason(opt).is_empty())
			if not choices.is_empty():
				finish_node(str(choices[0].next))
				return
		open_chat_contact("xinru")

func chat_action_resend() -> void:
	if active_id == "H02":
		if not state.has_story("effect/H02/credit"):
			action("credit", "H02")
		choices = current().get("choices",[]).filter(func(opt): return reason(opt).is_empty())
		if not choices.is_empty():
			var opt: Dictionary = choices[0]
			if not action(opt.get("action",""), active_id): return
			finish_node(str(opt.next))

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
		if str(data.get("style","")) == "message" and page() == "computer" and is_instance_valid(home.view) and home.view.has_method("sync_chat_view"):
			var labels: Array[String] = []
			for opt in choices: labels.append(str(opt.label))
			var waiting_mode := "resend" if active_id == "H02" else ("add_contact" if active_id == "H04" else "done")
			home.view.sync_chat_view(str(data.get("contact","xiao_a")), waiting_mode, labels, false)
			return
		ui.options(choices,data.get("input",""))
	elif data.has("wait") and not matches(data.wait):
		p.waiting = true
		show_current()
	else: finish_node()

func select(index: int) -> void:
	var data := current()
	var is_inline_msg: bool = str(data.get("style","")) == "message" and page() == "computer" and is_instance_valid(home.view) and home.view.has_method("sync_chat_view")
	if index < 0 or index >= choices.size() or (not ui.controls.visible and not is_inline_msg): return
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
	var finished_node := active_id
	state.mark_story("done/"+id)
	p["day/"+id] = state.day
	var was_chat := id in ["E01","E02","E03"]
	if was_chat: p.chat = (int(p.get("chat",0))+1) % 3
	cancel()
	if was_chat: resume_prior()
	if id == "G04" and page()=="computer": home.view.setup(state)
	if finished_node == "H06" and page()=="computer" and is_instance_valid(home.view) and home.view.has_method("sync_chat_view"):
		home.view.sync_chat_view("xinru", "done", [], false)
		home.view._build_todos()
		home.view._build_contacts()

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
		"credit":
			p.balance = int(p.get("balance",0))+1
		"resend":
			if int(p.get("balance",0)) < 1: return false
			p.balance = int(p.balance)-1
			_mark_chat_resent("xiao_a")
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
	if is_instance_valid(player): player.show()
	if state: state.story_pause(false)

func cancel() -> void:
	release_view()
	ui.reset()
	for key in ["node","root","line","waiting","lesson","organize"]: p.erase(key)
	active_id = ""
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
	if str(current().get("style","")) == "message" and page() == "computer" and key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		advance()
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
