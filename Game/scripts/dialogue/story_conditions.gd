extends RefCounted

static func matches(state: RefCounted, conditions: Dictionary) -> bool:
	if not conditions.get("stations",[]).is_empty() and state.station not in conditions.stations: return false
	var values := {"day":state.day,"account":state.account,"debt":state.debt}
	for key in values:
		if values[key] < conditions.get(key+"_min",-INF) or values[key] > conditions.get(key+"_max",INF): return false
	if conditions.has("blackout") and state.is_blackout() != conditions.blackout: return false
	for kind in conditions.get("has_items",{}):
		if state.material_count(kind) < conditions.has_items[kind]: return false
	for flag in conditions.get("flags_all",[]):
		if not state.content_flags.get(flag,false): return false
	for flag in conditions.get("flags_none",[]):
		if state.content_flags.get(flag,false): return false
	return true

