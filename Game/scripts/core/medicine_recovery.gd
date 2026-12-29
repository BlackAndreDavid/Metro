extends RefCounted
## Checkpoint transfers. The only record is a held station, or an empty station
## paired with one released physical item. Delivery replaces it with the plot flag.
const Items = preload("res://scripts/items/item_catalog.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const DRUG := "clobazam_tablets"
const CLINIC := "抚顺路"
const DONE := "hospital_med_done"
const DAY := "checkpoint/delivery_day"
const REWARD := "hospital_med_rewarded"
const INSTALLED := "mail_installed"
const CHECK := "checkpoint/dialogue"
const PREFIX := "checkpoint/item/"
const LOCATIONS := {"bag":"背包", "pocket":"口袋", "locker":"储物柜", "preparation":"整备区"}

static func permit() -> String:
	return Items.definition(DRUG).get("required_permit", "")

static func record(s, kind := DRUG) -> Dictionary:
	return s.content_flags.get(PREFIX + kind, {})

static func held_at(s, kind := DRUG) -> String:
	return record(s, kind).get("station", "")

static func released(s, kind := DRUG) -> bool:
	return not record(s, kind).is_empty() and held_at(s, kind).is_empty()

static func locate(s, kind: String, carried_only := false) -> Dictionary:
	var containers := ["bag", "pocket"]
	if not carried_only: containers.append_array(s.storage_containers())
	for name in containers:
		for entry in s.entries(name):
			if entry.kind == kind: return {"container":name, "entry":entry}
	return {}

static func available(s, kind: String) -> bool:
	if Items.permits.has(kind) or (kind == DRUG and s.has_story(DONE)): return false
	if not record(s, kind).is_empty() or not locate(s, kind).is_empty(): return false
	for dropped in s.trip_drops.values():
		if dropped.kind == kind: return false
	return true

static func issue_pending(s) -> bool:
	return s.has_story("meeting") and not s.has_story(DONE) and not released(s) and locate(s, permit()).is_empty()

static func _issue(s) -> String:
	if s.trip_active or s.station != CLINIC or released(s) or s.has_story(DONE): return ""
	var kind := permit()
	if Items.permits.get(kind) != DRUG: return "药品回收凭证配置无效。"
	var existing := locate(s, kind)
	if not existing.is_empty(): return "药品回收凭证已在" + LOCATIONS[existing.container] + "。"
	for container in ["bag", "pocket"]:
		var space: Dictionary = s.first_free_placement(kind, container)
		if space.is_empty(): continue
		s.entries(container).append(s.make_entry(kind, space.cell, space.rotated))
		return "药品回收凭证已放入" + LOCATIONS[container] + "。"
	return "凭证待领取，请腾出一格后在抚顺路站交易窗口领取。"

static func finish_meeting(s) -> String:
	if s.has_story("meeting"): return ""
	# The quest listener must see the item or the pending state on its first sync.
	var result := _issue(s)
	s.mark_story("meeting")
	return result

static func reissue(s) -> String:
	if not s.has_story("meeting"): return "请先完成面谈。"
	var result := _issue(s)
	if not result.is_empty(): s.quest_progress_changed.emit()
	return result

# Only a change of custody can enqueue an inspection. Keep the outcome through
# rescue dialogue, station arrival, and a reload before the next cabin frame.
static func _schedule(s, kind: String, outcome: String) -> void:
	if kind == DRUG and s.story.get("enabled", false):
		s.content_flags[CHECK] = outcome

static func station_label(place: String) -> String:
	return place if place.ends_with("站") else place + "站"

static func needs_search(s) -> bool:
	return s.has_story("meeting") and available(s, DRUG)

static func begin_trip(s) -> void:
	s.trip_permits.clear()
	for kind in Items.permits:
		var found := locate(s, kind, true)
		if not found.is_empty(): s.trip_permits[kind] = found.entry.id

static func settle(s) -> String:
	var messages := PackedStringArray()
	for cert in Items.permits:
		var kind: String = Items.permits[cert]
		if kind == DRUG and s.has_story(DONE): continue
		if released(s, kind):
			# Only reopen this specific source when the previously released item was actually lost.
			if locate(s, kind).is_empty(): s.content_flags.erase(PREFIX + kind)
			continue
		if not held_at(s, kind).is_empty(): continue
		var cargo := locate(s, kind, true)
		if cargo.is_empty(): continue
		var ticket := locate(s, cert, true)
		var authorized: bool = not ticket.is_empty() and ticket.entry.id == s.trip_permits.get(cert, -1)
		s.content_flags[PREFIX + kind] = {"source":cargo.entry.loot_source, "station":"" if authorized else s.station}
		if authorized:
			s.entries(ticket.container).erase(ticket.entry)
			_schedule(s, kind, "K02")
			messages.append("检查通过，%s已核销。" % s.item_name(cert))
		else:
			s.entries(cargo.container).erase(cargo.entry)
			_schedule(s, kind, "K01-B" if s.has_story("meeting") else "K01-A")
			messages.append("%s未通过检查，已由【%s】检查站暂存。凭%s领取。" % [s.item_name(kind), s.station, s.item_name(cert)])
	return "\n".join(messages)

static func claim(s, kind := DRUG) -> String:
	if s.trip_active or held_at(s, kind).is_empty() or s.station != held_at(s, kind): return "本站没有可领取的暂存药品。"
	if not locate(s, kind).is_empty() or (kind == DRUG and s.has_story(DONE)): return "药品已取回或交付。"
	var certificate: String = Items.definition(kind).get("required_permit", "")
	if Items.permits.get(certificate) != kind: return "药品回收凭证配置无效。"
	var ticket := locate(s, certificate, true)
	if ticket.is_empty(): return "请随身携带对应的药品回收凭证。"
	var entry: Dictionary = ticket.entry
	var cell := Vector2i(entry.x, entry.y)
	var cargo: Array[Dictionary] = s.entries(ticket.container)
	if ticket.container == "pocket" and not s.Equipment.pocket_slot(kind, cell, false): return "口袋位置无效。"
	if not s.fits_item(cargo, s.grid_size(ticket.container), kind, cell, false, false, entry.id):
		return "凭证所在位置无法放入药品。"
	var box: Dictionary = s.make_entry(kind, cell, false)
	box.loot_source = record(s, kind).source
	cargo[cargo.find(entry)] = box
	record(s, kind).station = ""
	_schedule(s, kind, "K03")
	s.quest_progress_changed.emit()
	return "%s已核销，已取回%s。" % [s.item_name(entry.kind), s.item_name(kind)]

static func can_deliver(s) -> bool:
	return not s.trip_active and s.station == CLINIC and s.has_story("meeting") and not s.has_story(DONE) and released(s) and not locate(s, DRUG, true).is_empty()

static func deliver(s) -> String:
	if not can_deliver(s): return "请在抚顺路站随身携带已放行的氯巴占片。"
	var box := locate(s, DRUG, true)
	s.entries(box.container).erase(box.entry)
	s.content_flags.erase(PREFIX + DRUG)
	s.content_flags[DAY] = s.day
	s.mark_story(DONE)
	return "氯巴占片已交给抚顺路医生。"

static func reward_pending(s) -> bool:
	return s.has_story(DONE) and s.content_flags.has(DAY) and not s.has_story(REWARD)

static func restore_delivery(s) -> void:
	if not s.has_story(DONE) or s.content_flags.has(DAY): return
	# Some transition saves have only the dialogue completion day.
	var stamp = s.story.get("day/L01", s.day)
	s.content_flags[DAY] = int(stamp) if s.valid_index(stamp, 1, s.day) else s.day

static func next_message(s) -> bool:
	return s.has_story(DONE) and s.day > int(s.content_flags.get(DAY, s.day)) and not s.has_story("done/L02")

# Like the G01 vehicle module, this is a unique onboard upgrade, independent
# of the backpack, the tradable spare part and the local chat installation.
static func receive_module(s) -> bool:
	if s.trip_active or s.station != CLINIC or not reward_pending(s): return false
	s.mark_story(REWARD)
	return true

static func install_module(s) -> bool:
	if s.trip_active or not s.has_story(REWARD) or s.has_story(INSTALLED): return false
	s.mark_story(INSTALLED)
	return true

static func update_quest(s, row: Dictionary) -> void:
	var held := held_at(s)
	var cert := locate(s, permit())
	var box := locate(s, DRUG)
	row.station_hint = CLINIC
	if not held.is_empty():
		row.title = "取回暂存药品，交给抚顺路医生"
	elif released(s) or not box.is_empty() or row.done:
		row.title = "将氯巴占片交给抚顺路医生"
	if row.done:
		row.progress_text = "已将氯巴占片交给抚顺路医生。"
	elif released(s):
		row.progress_text = "返回抚顺路站，见医生并确认交付。" if not locate(s, DRUG, true).is_empty() else "从%s取出药品，交给抚顺路医生。" % LOCATIONS.get(box.get("container",""), "车厢")
	elif not box.is_empty():
		row.station_hint = "检查站"
		row.progress_text = "携药返回检查站。"
	elif cert.is_empty():
		row.progress_text = "凭证待领取。请到抚顺路站交易窗口领证。"
		if not held.is_empty(): row.progress_text = "药品暂存在%s。" % station_label(held) + row.progress_text
	elif not held.is_empty():
		row.station_hint = held
		row.progress_text = "带证到%s领取暂存药品。" % station_label(held)
	else:
		row.station_hint = "江浦路"
		row.progress_text = "携证前往江浦路新华医院地下医疗区。"
	if not cert.is_empty() and cert.container in s.storage_containers():
		row.progress_text = "凭证在%s。" % LOCATIONS[cert.container] + row.progress_text
	row.toast_body = row.progress_text

static func validate_save(s, flags: Dictionary, containers: Array, active: Dictionary) -> String:
	if Items.reserved(active.get("kind", "")): return "管制物品或凭证误放在主动装备位。"
	var physical := {}
	var sources := {}
	for cargo in containers + [[active]]:
		for entry in cargo:
			if entry.is_empty(): continue
			for field in ["loot_source", "cell_source"]:
				if not entry.has(field): continue
				if sources.has(entry[field]): return "多个物品共用来源 " + entry[field]
				sources[entry[field]] = true
			if not Items.reserved(entry.kind): continue
			if physical.has(entry.kind): return "重复物品 " + entry.kind
			physical[entry.kind] = entry
	for cert in Items.permits:
		var kind: String = Items.permits[cert]
		var item: Variant = flags.get(PREFIX + kind, {})
		if not item is Dictionary: return "检查站记录格式错误 " + kind
		if kind == DRUG:
			if physical.has(cert) and not flags.get("plot/meeting", false): return "无面谈记录却持有药品回收凭证。"
			if flags.get("plot/" + DONE, false) and (not item.is_empty() or physical.has(cert) or physical.has(kind)):
				return "已交付的药品与库存或暂存记录冲突。"
			if flags.has(DAY) and (not flags.get("plot/" + DONE, false) or not s.valid_index(flags[DAY], 1, 2147483647)):
				return "药品交付日无效。"
		if item.is_empty():
			if physical.has(kind): return "缺少药品放行记录 " + kind
			continue
		if not s.Refresh.valid_source(item.get("source")) or not item.get("station") is String: return "检查站来源或站点无效 " + kind
		if item.station.is_empty():
			if physical.has(cert) or physical.get(kind, {}).get("loot_source", "") != item.source: return "已放行药品与库存不一致 " + kind
		elif not Rail.STATIONS.has(item.station) or physical.has(kind): return "暂存站无效或重复持有 " + kind
	return ""
