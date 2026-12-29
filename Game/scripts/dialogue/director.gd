extends Node
## Campaign events share Home's inventory and save. The view owns only presentation.
const SoundEvents = preload("res://scripts/core/sound_events.gd")
const View = preload("res://scripts/ui/dialogue_view.gd")
const DATA = "res://content/dialogue.json"
const PLAYER_LAYER = "ViewportContainer/Viewport/Root3840/CarriageWorld/PlayerLayer"
const Flags = preload("res://scripts/dialogue/story_conditions.gd")
const Recovery = preload("res://scripts/core/medicine_recovery.gd")
const FOLLOW_UPS := {"xiao_a":"I02-1", "xinru":"L02"}
const CHAT_SEQUENCE := ["H01", "H02", "H04", "H06", "I02-1", "L02"]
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
var trace := ""
var tutorial := false
var log_open := false
var suspended := {}
var seen_zones := {}
var queued_zones := {}
var zone_style := ""
var early := {}
var active_id := ""
var enabled := false
var chat_contact := ""

# 委托链用每段已读行数回放；编辑器新增的消息保留主干的字符串历史。
func _chat_history() -> Dictionary:
	var parser := JSON.new()
	if parser.parse(str(p.get("chat_history", "{}"))) == OK and parser.data is Dictionary:
		return parser.data
	return {}

func message_contact(data: Dictionary) -> String:
	return str(data.get("contact", "xinru" if active_id.begins_with("H06") else "xiao_a"))

func select_chat_choice(index: int) -> void:
	if not _chat_visible() or chat_contact.is_empty() or index < 0 or index >= choices.size(): return
	var option: Dictionary = choices[index]
	if not reason(option).is_empty() or not action(option.get("action",""),active_id): return
	finish_node(option.next)

func present_chat_line(data: Dictionary, index: int, who: String, text: String, is_player: bool) -> void:
	chat_contact = message_contact(data)
	ui.reset()
	var highlight := false
	if active_id in CHAT_SEQUENCE:
		p["chat/" + active_id] = index + 1
		if data.lines[index].get("action", "") == "credit":
			highlight = not state.has_story("effect/" + active_id + "/credit")
			action("credit", active_id)
	else:
		var logs := _chat_history()
		var entries: Array = logs.get(chat_contact, [])
		var key := "%s/%s/%s" % [p.get("root",active_id),active_id,index]
		if not entries.any(func(item): return item.get("key") == key):
			entries.append({"key":key,"who":who,"text":text,"side":"self" if is_player else "other","failed":data.get("failed",false)})
		logs[chat_contact] = entries
		p.chat_history = JSON.stringify(logs)
	choices = []
	var waiting := "stream"
	var labels: Array = []
	if index == data.lines.size()-1:
		choices = data.get("choices",[]).filter(func(option): return reason(option).is_empty())
		if not choices.is_empty():
			waiting = "choice"
			for option in choices: labels.append(option.label)
			if choices.size() == 1 and choices[0].get("action") == "resend": waiting = "resend"
			elif choices.size() == 1 and choices[0].label.contains("心如止水"): waiting = "add_contact"
	home.view.sync_chat_view(chat_contact, waiting, labels, highlight)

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
	ui.service.pressed.connect(_station_action)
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
	seen_zones.clear()
	queued_zones.clear()
	zone_style = ""
	pending.clear()
	suspended.clear()
	early.clear()
	active_id = ""
	tutorial = false
	# A completed pre-update interview must never issue the paper twice.
	if state.has_story("done/I01") and not state.has_story("meeting"):
		state.mark_story("meeting")
	chat_contact = ""
	if book.nodes.has(p.get("node","")):
		active_id = p.node
		tutorial = p.get("lesson",false)
		if active_id in CHAT_SEQUENCE:
			_restore_chat_progress()
		else:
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
		"fushun": return state.station == Recovery.CLINIC
		"after_delivery_day": return Recovery.next_message(state)
		"medicine_held": return not Recovery.held_at(state).is_empty()
		"needs_hospital": return Recovery.needs_search(state)
		"forgot_permit": return not state.trip_permits.has(Recovery.permit())
		"commissioned_check": return state.content_flags.get(Recovery.CHECK, "") == "K01-B"
		"can_deliver": return not session.has("later") and Recovery.can_deliver(state)
		"at_tongji": return state.station == "同济大学"
		"news_read": return page() == "cabin" and state.has_story("news_read")
		"eligible":
			var surface = home.surface_block
			return is_instance_valid(surface) and surface.get("active_garage") != null \
				and surface.current_street.allow_momo_meeting and surface.active_garage.allow_momo_meeting
		"room": return not state.first_free_placement("suit_cell","bag").is_empty()
		"full": return not matches("room")
		"food": return not carry("ration").is_empty()
		"copper": return state.material_count("copper") > 0
		"light": return not state.equipped_flashlight().is_empty()
		"battery": return state.installed_charge > 0
		"flashlight_on": return state.flashlight_on or trip.get("tried_empty_lamp", false)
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
	if rule.get("trigger") == "cabin" and state.content_flags.has(Recovery.CHECK): return "检查站结算中"
	if rule.get("id", "") == "I01" and state.has_story("meeting"): return "已经面谈"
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

func zone_rule(marker) -> Dictionary:
	if not enabled or not is_instance_valid(home.surface_block): return {}
	if marker.resident_only and not state.has_story("resident"): return {}
	if marker.required_flag != "" and not matches(marker.required_flag): return {}
	if marker.required_item != "" and carry(marker.required_item).is_empty(): return {}
	var key: String = home.surface_block.zone_key(marker)
	var last := int(p.get(key, -1))
	if (marker.frequency == 1 and last >= 0) or (marker.frequency == 2 and last == state.day): return {}
	var best := {}
	var registered := false
	for original in book.events:
		if marker.dialogue_id != "":
			if original.id != marker.dialogue_id: continue
		elif marker.event_name.is_empty() or (original.trigger != marker.event_name and marker.event_name not in original.get("also", [])):
			continue
		registered = true
		var candidate: Dictionary = original.duplicate()
		# An explicit per-zone frequency replaces only the global repeat limits.
		if marker.frequency != 0:
			candidate.erase("once")
			candidate.erase("cooldown_days")
		if reason(candidate).is_empty() and (best.is_empty() or candidate.priority > best.priority):
			best = candidate
	if not registered and book.nodes.has(marker.dialogue_id):
		best = {"id": marker.dialogue_id, "priority": 50}
	if best.is_empty() or not book.nodes.has(best.id) or best.id in [active_id, p.get("root", "")]: return {}
	if marker.dialogue_id == "" and marker.frequency == 0 and marker.presentation == 0:
		if marker.event_name in pending: return {}
		best.source = marker.event_name
	else:
		if key in pending: return {}
		best.source = key
		best.zone_style = ["", "radio", "portrait"][marker.presentation]
		best.priority = mini(best.priority, 59)
	return best

func notify_zone(marker) -> void:
	var rule := zone_rule(marker)
	if rule.is_empty(): return
	if rule.has("zone_style"): queued_zones[rule.source] = rule
	notify(rule.source)

func can_play_surface_event(trigger: Variant) -> bool:
	if trigger is Node2D: return not zone_rule(trigger).is_empty()
	if not enabled or trigger in pending: return false
	var rule := choose_event(trigger)
	return not rule.is_empty() and rule.id != active_id

func notify_flashlight_attempt() -> void:
	# A missing lamp or exhausted cell must not block the shelter lesson.
	if p.get("waiting",false) and current().get("wait","") == "flashlight_on" and state.installed_charge <= 0:
		trip.tried_empty_lamp = true

func notify(kind: String) -> void:
	if kind in ["depart","timeout","return"]: trip.clear()
	if not enabled: return
	if kind.begins_with("pickup/"):
		trip.pickup = true
		if kind=="pickup/suit_cell" and state.sheltered_ms>=0 and state.has_story("independent"): state.mark_story("cell")
	# F03 的资格以拾取时为准。通用拾取进度已记录，派发时仍会再核对剧情条件。
	if kind in ["money", "pickup/money", "pickup/banknote"] and not can_play_surface_event(kind): return
	if kind == "shelter":
		trip.shelter = true
		if state.has_story("independent"): state.mark_story("explored")
		if matches("eligible"):
			home.surface_block.set_garage_child_visible(not choose_event("character/momo").is_empty())
	if kind in ["depart","timeout","return"]:
		elapsed = 0
		seen_zones.clear()
		queued_zones.clear()
		early.clear()
		if kind == "return": state.mark_story("returned")
		pending.clear()
		cancel()
	if kind not in pending: pending.append(kind)

func _process(delta: float) -> void:
	if not is_instance_valid(home.view): return
	if state != home.state: bind_state()
	var screen := page()
	ui.visible = screen not in ["rules","game_over"] and state.game_over_reason.is_empty() and not is_instance_valid(home.settings_panel)
	if (not ui.visible or ui.ending != null or screen != "cabin") and is_instance_valid(spot):
		spot.clear_prompt()
	if not ui.visible or ui.ending != null: return
	var cabin = home.view.get_node_or_null("CabinArtwork") if screen == "cabin" else null
	var layer = cabin.get_node_or_null(PLAYER_LAYER) if cabin else null
	player = layer.get_node("Player") if layer else null
	spot = layer.get_node("Momo") if layer else null
	if spot:
		var event := _talk_event(cabin)
		spot.update_range(player.position.x, state.has_story("resident"), not event.is_empty() and active_id.is_empty(),
			p.get("钼钼","钼钼"), event.get("id") == "M01")
		if ui.style == "portrait" and ui.panel:
			player.hide()
			spot.hide()
	if not enabled and active_id.is_empty(): return
	if not chat_contact.is_empty() and not _chat_visible():
		cancel()
	if screen != last_page:
		if last_page == "computer" and active_id.is_empty(): ui.reset()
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
		session.erase("later")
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
	if not available():
		ui.offer("")
		return
	if not pending.is_empty():
		dispatch()
	if screen == "cabin" and active_id.is_empty() and enabled:
		var inspection := str(state.content_flags.get(Recovery.CHECK, ""))
		if not inspection.is_empty():
			var result := choose_event("checkpoint/" + ("K01" if inspection.begins_with("K01-") else inspection))
			if result.is_empty(): state.content_flags.erase(Recovery.CHECK)
			else: begin(result)
		elif state.station == Recovery.CLINIC and Recovery.reward_pending(state) \
				and not state.has_story("mail_deferred") and not state.has_story("done/L03"):
			# Also resumes saves made with the second milestone after actual handover.
			begin({"id":"L01-Doctor"})
			p.root = "L01"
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
	elif screen == "computer" and state.has_story("online") and not state.has_story("chat_opened/xiao_a") and not state.has_story("appointment"):
		var installed: Dictionary = book.nodes.G04
		var in_list: bool = home.view.is_contact_open()
		ui.guide("点击「小A」，开始聊天" if in_list else installed.get("guide", ""))
		focus_target("ContactRow_0" if in_list else installed.get("focus", ""), cabin)
	ui.offer(_station_offer() if active_id.is_empty() and screen == "cabin" and cabin and not cabin._auto_walking else "")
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
		if key == "BatteryGrid" and page() == "gear" and home.gear_page().has_method("battery_focus"):
			target = home.gear_page().battery_focus()
		else:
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
	ui.highlight(rect, cabin.get_node_or_null("ViewportContainer/Viewport/Root3840/CarriageWorld/PlayerLayer") if cabin else null)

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
	for marker in get_tree().get_nodes_in_group("metro_story_zones"):
		if marker.trigger_mode != marker.Mode.ENTER: continue
		if surface.story_distance(marker) > marker.radius:
			seen_zones.erase(marker)
		elif not seen_zones.has(marker) and can_play_surface_event(marker):
			seen_zones[marker] = true
			notify_zone(marker)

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
		var rule: Dictionary = queued_zones[trigger] if queued_zones.has(trigger) else choose_event(trigger)
		if rule.is_empty() or (queued_zones.has(trigger) and not reason(rule).is_empty()):
			queued_zones.erase(trigger)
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
	queued_zones.erase(source)
	begin(selected)

func begin(rule: Dictionary) -> void:
	if not book.nodes.has(rule.id): return
	cancel()
	p.root = rule.id
	if rule.id == "PackFull": state.mark_story("pack_hint_seen")
	if rule.has("zone_style"):
		p[rule.source] = state.day
		zone_style = rule.zone_style
	tutorial = rule.id[0] in ["A","B"]
	p.lesson = tutorial
	trace = "触发 " + rule.id
	goto_node(rule.id)

func goto_node(id: String) -> void:
	# Both the arrival event and the map lesson lead to B11.
	if id == "B11" and not state.has_story("news_read") and not state.has_story("independent"):
		id = "B10News"
	if not book.nodes.has(id):
		push_warning("剧情节点不存在 " + id)
		cancel()
		return
	active_id = id
	guided_target = ""
	if id=="B11": early.erase("trade_closed")
	p.node = id
	p.line = 0
	if id in CHAT_SEQUENCE:
		p.line = clampi(int(p.get("chat/" + id, 1)) - 1, 0, current().lines.size() - 1)
		if id == "H06":
			state.mark_story("contact/xinru")
			state.mark_story("chat_opened/xinru")
	p.waiting = current().get("guide_only", false)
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
			if is_instance_valid(spot):
				spot.clear_prompt()
				spot.hide()
	else: release_view()

# Keep the current partner on screen for the player's replies, including an opening question.
func _partner_id(data: Dictionary, index: int) -> String:
	for i in range(index, -1, -1):
		var id := str(data.lines[i].get("character", "")) if data.lines[i] is Dictionary else ""
		if id not in ["", "player", "narrator", "system"]:
			return id
	if data.has("partner"):
		return data.partner
	for i in range(index + 1, data.lines.size()):
		var id := str(data.lines[i].get("character", "")) if data.lines[i] is Dictionary else ""
		if id not in ["", "player", "narrator", "system"]:
			return id
	return ""

func _resting_portrait(id: String) -> String:
	var actor: Dictionary = book.characters.get(id, {})
	var animation: Dictionary = actor.get("animations", {}).get(actor.get("default_animation", ""), {})
	var frames: Array = animation.get("frames", [])
	return frames[0] if not frames.is_empty() else actor.get("portrait", "")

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
		if zone_style != "": entry.style = zone_style
		var animations: Dictionary = character.get("animations", {})
		var animation_name: String = entry.get("animation", character.get("default_animation", ""))
		entry.character_animation = animations.get(animation_name, {})
		if entry.style == "portrait":
			var partner := _partner_id(data, index)
			entry.player_texture = _resting_portrait("player")
			entry.npc_texture = _resting_portrait(partner)
			entry.npc_speaking = character_id == partner
			if character_id == "system":
				entry.show_portrait = entry.get("show_portrait", not partner.is_empty())
		if not entry.has("show_portrait"):
			entry.show_portrait = not str(entry.texture).is_empty() or not entry.character_animation.is_empty()
	else:
		var parts := str(sentence).split("｜", true, 1)
		speaker = parts[0] if parts.size() > 1 else ""
		text = parts[-1]
		is_player = speaker in ["你", "主角", "{阿锈}"]
		entry.merge(data.get("overrides", {}).get(str(index), {}), true)
		if zone_style != "": entry.style = zone_style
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

# 旧存档的剧情字段只接受文本、布尔值和整数。按段保存已显示的行数，
# 回看时用原剧情还原气泡，不重复执行充值、重发和委托。
func _restore_chat_progress() -> void:
	if active_id in FOLLOW_UPS.values():
		p["chat/" + active_id] = int(p.get("line", 0)) + 1
		cancel()
		return
	# 旧版 G04 直接进入消息演出，中途存档也应从联系人继续。
	for id in CHAT_SEQUENCE:
		if id == active_id:
			p["chat/" + id] = int(p.get("line", 0)) + 1
			break
		p["chat/" + id] = book.nodes[id].lines.size()
	state.mark_story("done/G04")
	state.mark_story("chat_opened/xiao_a")
	if active_id == "H06":
		state.mark_story("contact/xinru")
		state.mark_story("chat_opened/xinru")
	cancel()

func unread_chat(cid: String) -> bool:
	return cid in FOLLOW_UPS and not choose_event("follow_up/" + cid).is_empty()

func _chat_complete(cid: String) -> bool:
	return state.has_story("appointment") or (cid == "xiao_a" and state.has_story("contact/xinru"))

func get_chat_log(cid: String) -> Array:
	# 老主干存档已有 G04/Hxx 行，避免用新版台词回放时出现第二份。
	var entries := []
	for entry in _chat_history().get(cid, []):
		if not entry is Dictionary: continue
		var parts := str(entry.get("key", "")).split("/")
		if parts.size() == 3 and parts[1] in CHAT_SEQUENCE: continue
		entries.append(entry)
	var complete := _chat_complete(cid)
	for id in CHAT_SEQUENCE:
		var data: Dictionary = book.nodes.get(id, {})
		if data.get("contact", "") != cid: continue
		var count := int(p.get("chat/" + id, 0))
		if id in FOLLOW_UPS.values():
			if state.has_story("done/" + id): count = data.lines.size()
			elif not unread_chat(cid): continue
		elif complete: count = data.lines.size()
		for i in mini(count, data.lines.size()):
			entries.append(_chat_entry(id, data, i))
	return entries

func _chat_entry(node_id: String, data: Dictionary, line_index: int) -> Dictionary:
	var line: Dictionary = data.lines[line_index]
	var is_player: bool = line.character == "player"
	var speaker: String = book.characters[line.character].name
	var who := str(p["阿锈"]) if is_player and p.has("阿锈") else resolve(speaker)
	var text := resolve(line.text)
	var marked := bool(line.get("failed", false))
	var resent: bool = marked and state.has_story("effect/H02/resend")
	var rec := {
		"node": node_id,
		"line": line_index,
		"who": who,
		"text": text.trim_suffix("❗") if marked else text,
		"failed": marked and not resent,
		"resent": resent,
	}
	if line.has("card_name"):
		rec.kind = "card"
		rec.side = "sys"
		rec.card_name = line.card_name
	elif line.character == "system":
		rec.kind = "sys"
		rec.side = "sys"
	else:
		rec.kind = "msg"
		rec.side = "self" if is_player else "other"
	return rec

func get_comm_balance() -> int:
	return int(p.get("balance", 0))

func get_added_contacts() -> Array[String]:
	var out: Array[String] = []
	if state.has_story("contact/xinru") or state.has_story("appointment"):
		out.append("心如止水")
	return out

func open_chat_contact(cid: String) -> void:
	if page() != "computer" or not state.has_story("online") or not available(): return
	if cid not in ["xiao_a", "xinru"]: return
	if cid == "xinru" and get_added_contacts().is_empty(): return
	if not active_id.is_empty() and current().get("style") != "message": return
	if current().get("style") == "message" and message_contact(current()) == cid:
		show_current()
		return
	if unread_chat(cid):
		state.mark_story("chat_opened/" + cid)
		begin(choose_event("follow_up/" + cid))
		return
	if _chat_complete(cid):
		cancel()
		state.mark_story("chat_opened/" + cid)
		home.view.sync_chat_view(cid, "done")
		return
	var records := get_chat_log(cid).filter(func(entry): return entry.has("node"))
	if records.is_empty():
		var entry := choose_event("contact/" + cid)
		state.mark_story("chat_opened/" + cid)
		if entry.is_empty():
			home.view.sync_chat_view(cid, "done")
		else:
			begin(entry)
	else:
		# H06 仍属于小A引出的同一条委托，续读时不再触发入口或重演推荐。
		begin({"id": records[-1].node})
		p.root = "H01"

func _chat_visible() -> bool:
	return page() == "computer" and is_instance_valid(home.view) and home.view.is_chat_open()

func chat_action_resend() -> void:
	for index in choices.size():
		if choices[index].get("action") == "resend" and get_comm_balance() >= 1:
			select_chat_choice(index)
			return

func chat_action_add_contact(contact_name: String) -> void:
	if contact_name == "心如止水" and choices.size() == 1 and choices[0].label.contains(contact_name):
		select_chat_choice(0)

func resolve(text: String) -> String:
	return text.replace("{钼钼}",p.get("钼钼","钼钼")).replace("{阿锈}",p.get("阿锈","阿锈")).replace("{站点}",state.station)

func advance() -> void:
	if ui.ending != null: return
	var data := current()
	if data.is_empty() or p.get("waiting",false) or ui.controls.visible: return
	if not chat_contact.is_empty() and (not _chat_visible() or not choices.is_empty()): return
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
	var op: String = opt.get("action","")
	match op:
		"stay":
			if active_id == "L01": session.later = true
			if active_id == "L01-Doctor": state.mark_story("mail_deferred")
			cancel()
			return
		"leave":
			var check_cell := active_id == "I03-Permit"
			cancel()
			if page() == "gear" and not state.trip_active:
				if check_cell and _warn_cell(): return
				home.depart_prepared()
			return
		"take_medicine":
			var slot := int(trip.get("medicine_slot",-1))
			cancel()
			if slot >= 0 and state.trip_active and state.ground_kind(slot) == Recovery.DRUG:
				home.pick_up_surface_item(slot, true)
			return
		"deliver_medicine":
			if not Recovery.can_deliver(state):
				cancel()
				return
			_station_notice(Recovery.deliver(state))
		"receive_mail_module":
			if not Recovery.receive_module(state):
				cancel()
				_station_notice("请回抚顺路站领取邮件收发模块。")
				return
		"install_mail":
			if not Recovery.install_module(state):
				cancel()
				return
		_:
			if not action(op, active_id): return
	finish_node(opt.next)

func submit(value: String) -> void:
	if not current().has("input") or value.strip_edges().is_empty(): return
	p[current().input] = value.strip_edges().left(8)
	finish_node()

func finish_node(target := "") -> void:
	var data := current()
	for flag in data.get("set",[]):
		if flag == "meeting":
			var notice: String = state.Recovery.finish_meeting(state)
			if not notice.is_empty():
				var cabin = home.view.get_node_or_null("CabinArtwork") if is_instance_valid(home.view) else null
				if cabin != null: cabin.show_toast(notice)
				else: home.report(notice)
		else:
			state.mark_story(flag)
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
	if id == "D02" and is_instance_valid(home.surface_block):
		home.surface_block.set_garage_child_visible(false)
		home.surface_block.update_interaction_visuals()
	var was_chat := id in ["E01","E02","E03"]
	if was_chat: p.chat = (int(p.get("chat",0))+1) % 3
	if id in ["K01","K02","K03"]:
		state.content_flags.erase(Recovery.CHECK)
		var result: String = state.checkpoint_notice
		state.checkpoint_notice = ""
		if id == "K01": result = "氯巴占片已暂存于%s检查站，可凭药品回收凭证领取。" % Recovery.station_label(Recovery.held_at(state))
		elif result.is_empty(): result = "药品回收凭证已核销。" if id == "K02" else "凭证已核销，已取回氯巴占片。"
		_station_notice(result)
	if data.has("ending"):
		# Keep the cabin frozen until the player chooses free play or confirms exit.
		if is_instance_valid(player): player.show()
		if is_instance_valid(spot): spot.show()
		ui.show_ending(data.ending, cancel, home.return_to_menu)
		return
	var cid := chat_contact
	cancel()
	if was_chat: resume_prior()
	if page() == "computer" and (id == "G04" or not cid.is_empty()):
		home.view.refresh_story()
		if not cid.is_empty(): home.view.sync_chat_view(cid, "done")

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

func can_swap_cell(selection: Dictionary) -> bool:
	if not state.trip_active or state.remaining_ms() <= 0 or ui.blocking or not available(): return false
	if selection.get("source") not in ["bag", "pocket"]: return false
	return state.find_entry(selection.source, selection.get("id", -1)).get("kind") == "suit_cell"

func swap_cell(selection: Dictionary) -> bool:
	if not can_swap_cell(selection): return false
	# Same footprint and identity, even if the source container is full.
	var entry: Dictionary = state.find_entry(selection.source, selection.id)
	entry.kind = "old_suit_cell"
	home.clear_selection()
	refill()
	return true

func refill() -> void:
	var full: int = state.trip_limit() * 1000
	if state.sheltered_ms >= 0:
		state.sheltered_ms = full
	else:
		var now: int = state.story_clock_ms if state.story_clock_ms >= 0 else Time.get_ticks_msec()
		state.trip_deadline_ms = now + full
	trip.cell_used = true
	home.update_trip_clock()
	home.update_surface_pack(false)
	SoundEvents.play("battery_swap")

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
	zone_style = ""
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

# Both the overhead marker and the E press use the same event and live cabin state.
func _talk_event(cabin) -> Dictionary:
	if not cabin or not available() or ui.blocking or ui.ending != null or not state.has_story("resident"): return {}
	if cabin._auto_walking or cabin._pending_action.is_valid() or state.content_flags.has(Recovery.CHECK): return {}
	var event := choose_event(spot.event_name)
	if event.get("id") == "M01" and not active_id.is_empty(): return {}
	return event

func talk() -> bool:
	if page() != "cabin" or not is_instance_valid(spot) or not is_instance_valid(player): return false
	if not spot.is_visible_in_tree() or not spot.in_range(player.position.x): return false
	var event := _talk_event(home.view.get_node_or_null("CabinArtwork"))
	if event.is_empty(): return false
	if not active_id.is_empty():
		for key in ["node","root","line","waiting","lesson"]:
			if p.has(key): suspended[key] = p[key]
	begin(event)
	return true

func start_character_encounter(id: String) -> bool:
	if ui.blocking or not available():
		return false
	# The first solo radio line can still be playing when the player reaches the stool.
	var interrupt_intro := id == "momo" and active_id == "D01"
	if not active_id.is_empty() and not interrupt_intro: return false
	var rule := choose_event("character/" + id)
	if rule.is_empty():
		return false
	if id == "momo":
		if not enabled or not is_instance_valid(home.surface_block): return false
		var child = home.surface_block.interaction().get("piece")
		if not child or child.character_id != id: return false
		# Once conversation starts, the dialogue nameplate replaces the overhead label.
		var tag = child.get_node_or_null("NameTag")
		if tag: tag.hide()
	if interrupt_intro: finish_node()
	begin(rule)
	return true

func handle(ev: InputEvent) -> bool:
	if ui.ending != null: return ev is InputEventKey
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
	if key == KEY_C and state.trip_active and not ui.blocking and available() and not home.view.get("pack_open"):
		if trip.get("free_cell",false) and state.remaining_ms() > 0:
			trip.free_cell = false
			refill()
			return true
		var cell := carry("suit_cell")
		if not cell.is_empty():
			return swap_cell({"source": "bag" if cell in state.inventory else "pocket", "id": cell.id})
	if not chat_contact.is_empty() and _chat_visible() and key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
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

# Station actions reuse the same custody and departure operations as Trade and Home.
func _station_notice(text: String) -> void:
	var cabin = home.view.get_node_or_null("CabinArtwork")
	if cabin: cabin.show_toast(text)
	else: home.report(text)

func _station_offer() -> String:
	if state.trip_active or state.content_flags.has(Recovery.CHECK): return ""
	if state.station == Recovery.CLINIC:
		if Recovery.reward_pending(state) and not state.has_story(Recovery.INSTALLED): return "领取邮件收发模块"
		if Recovery.issue_pending(state): return "领取药品回收凭证"
		if Recovery.can_deliver(state): return "交付氯巴占片"
	if Recovery.held_at(state) == state.station and not Recovery.locate(state, Recovery.permit(), true).is_empty():
		return "凭证领取暂存药品"
	if state.has_story(Recovery.REWARD) and not state.has_story(Recovery.INSTALLED):
		return "安装邮件收发模块"
	return ""

func _station_action() -> void:
	if not available() or page() != "cabin" or not active_id.is_empty(): return
	match _station_offer():
		"领取药品回收凭证": _station_notice(Recovery.reissue(state))
		"凭证领取暂存药品": claim_medicine()
		"交付氯巴占片": start_delivery()
		"领取邮件收发模块":
			if Recovery.receive_module(state):
				begin({"id":"L01-Reward"})
				p.root = "L01"
			else: _station_notice("请回抚顺路站领取邮件收发模块。")
		"安装邮件收发模块": begin({"id":"MailInstall"})

func claim_medicine() -> void:
	if not enabled or not available() or page() not in ["cabin","trade"] or state.content_flags.has(Recovery.CHECK): return
	var result := Recovery.claim(state)
	if state.content_flags.get(Recovery.CHECK) == "K03":
		state.checkpoint_notice = result
		if page() == "trade": home.show_cabin()
	elif page() == "trade": home.view.refresh(result)
	else: _station_notice(result)

func start_delivery() -> void:
	if not enabled or not available() or page() not in ["cabin","trade"] or not active_id.is_empty(): return
	if not Recovery.can_deliver(state) or state.content_flags.has(Recovery.CHECK): return
	session.erase("later")
	if page() == "trade": home.show_cabin()
	begin({"id":"L01"})

func departure_warning() -> bool:
	if not enabled or page() != "gear": return false
	if ui.blocking: return true
	if state.station != "江浦路" or not Recovery.needs_search(state): return false
	if Recovery.locate(state, Recovery.permit(), true).is_empty():
		var warning := choose_event("before_hospital/permit")
		if not warning.is_empty():
			begin(warning)
			return true
	return _warn_cell()

func _warn_cell() -> bool:
	var warning := choose_event("before_hospital/cell")
	if warning.is_empty() or not carry("suit_cell").is_empty(): return false
	if state.market_offer("stock","suit_cell").get("remaining", 0) <= 0: return false
	state.mark_story("done/I03-Cell")
	begin(warning)
	return true

func inspect_box(slot: int) -> bool:
	if not enabled or state.trip_drops.has(slot) or state.has_story("done/J06"): return false
	if not ui.blocking:
		var rule := choose_event("inspect/transfer_box")
		if rule.is_empty(): return false
		trip.medicine_slot = slot
		begin(rule)
		if trip.get("box_examined", false):
			p.line = current().lines.size() - 1
			show_current()
			advance()
		trip.box_examined = true
	return true
