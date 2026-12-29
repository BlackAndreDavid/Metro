extends RefCounted
const Items = preload("res://scripts/items/item_catalog.gd")
static func roll(state: RefCounted, point: Dictionary, station: String, index: int) -> String:
	var token := "cabinet/"+str(point.get("spawn_id",point.get("cabinet",index)))+"/"+str(point.get("roll",0))
	if float(state.station_roll(station,token+"/chance",1000000))/1000001.0 >= float(point.get("chance",1)): return ""
	var total := 0.0
	var choices: Array = point.get("choices",[])
	for choice in choices:
		if not Items.reserved(choice.kind) and not Items.definition(choice.kind).get("deleted",false) and Items.definition(choice.kind).get("enabled",true): total += float(choice.weight)
	if total <= 0: return ""
	var random_value: float = float(state.station_roll(station,token+"/item",1000000))/1000001.0*total
	for choice in choices:
		if Items.reserved(choice.kind) or Items.definition(choice.kind).get("deleted",false) or not Items.definition(choice.kind).get("enabled",true): continue
		random_value -= float(choice.weight)
		if random_value < 0: return Items.runtime_id(choice.kind)
	return ""

# The point, day and world seed determine the roll, independent of the station used to depart.
static func special_pickup(state: RefCounted, piece, id: String, radiation: int) -> String:
	var rates := [float(piece.red_low), float(piece.red_medium), float(piece.red_high)]
	var red: bool = state.station_roll(id, "special-grade", 9999) < roundi(rates[clampi(radiation, 1, 3) - 1] * 100)
	if red:
		var rare := _pool(state, id, piece.red_weights, true)
		if not rare.is_empty(): return rare
	var weights: Dictionary = piece.loot_weights
	if weights.is_empty(): weights = {piece.item_kind: 1.0}
	return _pool(state, id, weights, false)

static func _pool(state: RefCounted, id: String, weights: Dictionary, red: bool) -> String:
	var choices := []
	for key in weights:
		var data := Items.definition(key)
		if data.is_empty() or Items.runtime_id(key) == "engine" or weights[key] <= 0: continue
		if (int(data.get("rarity", 0)) == 3) != red: continue
		choices.append({"kind": key, "weight": weights[key]})
	return roll(state, {"spawn_id": id, "choices": choices}, id, 0)
