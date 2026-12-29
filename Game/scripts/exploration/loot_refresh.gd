extends RefCounted
## Only opt-in sources use this namespace. Legacy collected/market rolls stay intact.
const Items = preload("res://scripts/items/item_catalog.gd")
const DEPARTURES := "pickup/departures"
const DAILY := "pickup/day/"
const ONCE := "pickup/once/"
const SOURCE := "point/"
enum Cycle { LEGACY, DAY, TRIP, ONCE }
enum Finish { PICKED, RETURNED, QUEST }

static func valid_source(key: Variant) -> bool:
	if not key is String or not key.begins_with(SOURCE) or key.length() > 1024: return false
	var parts: PackedStringArray = key.replace("point/uid://", "point/uid_").split("/")
	return parts.size() >= 3 and not parts.has("") and not parts.has("..")

static func next_day(flags: Dictionary) -> void:
	for key in flags.keys():
		if str(key).begins_with(DAILY): flags.erase(key)

static func begin_trip(s) -> void:
	s.content_flags[DEPARTURES] = int(s.content_flags.get(DEPARTURES, 0)) + 1

static func clear_trip(s) -> void:
	for key in s.trip_sources:
		if key.begins_with(SOURCE): s.collected.erase(key)
	s.trip_sources.clear()

static func roll_key(s, piece, id: String) -> String:
	match piece.refresh_policy:
		Cycle.LEGACY: return id
		Cycle.DAY: return "day/" + id
		_: return "departure/%d/%s" % [int(s.content_flags.get(DEPARTURES, 0)), id]

static func register(s, piece, point: Dictionary) -> String:
	var key: String = SOURCE + point.id
	if piece.refresh_policy == Cycle.LEGACY:
		key = ("street-special/" if point.get("special", false) else "street-loot/") + point.id
		if piece.required_flag.is_empty(): return key
	if piece.refresh_policy == Cycle.ONCE and piece.once_condition == Finish.QUEST and s.has_story(piece.completion_flag):
		s.content_flags[ONCE + key] = true
	s.trip_sources[key] = {"cycle":piece.refresh_policy, "finish":piece.once_condition,
		"completion":piece.completion_flag, "required":piece.required_flag}
	return key

static func on_story_flag(s, flag: String) -> void:
	for key in s.trip_sources:
		var rule: Dictionary = s.trip_sources[key]
		if rule.cycle == Cycle.ONCE and rule.finish == Finish.QUEST and rule.completion == flag:
			s.content_flags[ONCE + key] = true

static func _owned(s, key: String) -> bool:
	for cargo in s.all_cargo_arrays() + [[s.backpack_item, s.active_item]]:
		for entry in cargo:
			if entry.get("loot_source") == key or entry.get("cell_source") == key: return true
	return false

static func visible(s, key: String, kind: String) -> bool:
	var rule: Dictionary = s.trip_sources[key]
	if not rule.required.is_empty() and not s.has_story(rule.required): return false
	match rule.cycle:
		Cycle.DAY: return not s.content_flags.has(DAILY + key)
		Cycle.ONCE:
			if Items.reserved(kind): return s.Recovery.available(s, kind)
			if s.content_flags.has(ONCE + key): return false
			if rule.finish == Finish.QUEST:
				return not s.has_story(rule.completion) and not _owned(s, key)
	return true

static func picked(s, key: String, entry: Dictionary) -> void:
	if not s.trip_sources.has(key): return
	var rule: Dictionary = s.trip_sources[key]
	if rule.cycle == Cycle.DAY:
		s.content_flags[DAILY + key] = true
	elif rule.cycle == Cycle.ONCE:
		if rule.finish == Finish.PICKED:
			s.content_flags[ONCE + key] = true
		else:
			entry.loot_source = key

static func returned(s) -> void:
	for key in s.trip_sources:
		var rule: Dictionary = s.trip_sources[key]
		if rule.cycle != Cycle.ONCE: continue
		if rule.finish == Finish.QUEST and s.has_story(rule.completion):
			s.content_flags[ONCE + key] = true
		# Check the actual surviving instance, never another stack of the same kind.
		if rule.finish != Finish.RETURNED or not s.collected.has(key): continue
		for cargo in [s.inventory, s.pocket, [s.backpack_item, s.active_item]]:
			for entry in cargo:
				if entry.get("loot_source") == key and not Items.reserved(entry.kind):
					s.content_flags[ONCE + key] = true
					entry.erase("loot_source")
				if entry.get("cell_source") == key:
					s.content_flags[ONCE + key] = true
					entry.erase("cell_source")
