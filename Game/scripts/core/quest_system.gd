extends RefCounted
## Conditions are evaluated in configuration order. Only notification receipts are saved.
const PATH := "res://content/quests.json"
const UNSEEN := "quest/unseen"
static var _definitions: Array = []

# A single task follows the actual upgrade. A deferred installation is not an install.
static func mail_step(state: RefCounted) -> String:
	if state.has_story("done/M01"): return "done"
	if state.has_story(state.Recovery.INSTALLED):
		return "talk" if state.has_story("resident") else ""
	return "install" if state.has_story(state.Recovery.REWARD) else "claim"

static func get_visible_quests(state: RefCounted) -> Array[Dictionary]:
	if _definitions.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not data is Dictionary or not data.get("quests") is Array:
			push_error("Invalid quest data in " + PATH)
			return []
		_definitions = data.quests
	var rows: Array[Dictionary] = []
	var completed := {}
	for definition in _definitions:
		if not state.has_story(definition.unlock): continue
		var ready := true
		for prior in definition.get("requires", []):
			if not completed.get(prior, false): ready = false
		if not ready: continue
		var row: Dictionary = definition.duplicate()
		if row.has("repair_level"):
			row.done = state.auto_repair_level >= row.repair_level
			row.progress_text = "同济大学站 · 汽修培训 %d / %d 级" % [mini(state.auto_repair_level, row.repair_level), row.repair_level]
		else:
			row.done = state.has_story(row.complete)
		if row.id == "m_hospital_med": state.Recovery.update_quest(state, row)
		if row.id == "m_mail_finale":
			row.step = mail_step(state)
			if row.step.is_empty(): continue
			if row.done:
				row.progress_text = "和钼钼聊过了。"
			else:
				row.merge(row.steps.get(row.step, {}), true)
			row.toast_body = row.progress_text
		completed[row.id] = row.done
		rows.append(row)
	return rows

static func sync(state: RefCounted, emit_toasts := true) -> Array[Dictionary]:
	var notices: Array[Dictionary] = []
	var flags: Dictionary = state.content_flags
	for row in get_visible_quests(state):
		var accepted := "quest/notified/" + str(row.id)
		if row.has("step"): accepted += "/" + ("talk" if row.done else str(row.step))
		var finished := "quest/completed/" + str(row.id)
		var new_task := not flags.has(accepted)
		if new_task:
			flags[accepted] = true
			if emit_toasts:
				flags[UNSEEN] = true
				notices.append({"task":row, "completed":false})
		if row.done and not flags.has(finished):
			flags[finished] = true
			# Prior tutorial progress is shown on the receipt, without a fifth pop-up.
			if emit_toasts and not new_task:
				notices.append({"task":row, "completed":true})
	return notices

static func has_unseen(state: RefCounted) -> bool:
	return state.content_flags.get(UNSEEN, false)

static func mark_seen(state: RefCounted) -> void:
	state.content_flags.erase(UNSEEN)
