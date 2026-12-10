extends RefCounted

const Content = preload("res://scripts/content/content_registry.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const Station = preload("res://scripts/exploration/station.gd")

static func level(world_seed: int, day: int) -> Dictionary:
	var path: String = Content.registry().get("shared_map", {}).get("level", "")
	var data := Content.load_level(path, "shared", world_seed, day)
	if data.is_empty():
		data = Content.load_level("res://content/levels/postal.json", "shared", world_seed, day)
	return data

static func stations(data: Dictionary) -> Dictionary:
	var portals := {}
	for portal in data.get("stations", []):
		portals[portal.name] = portal
	var slots: Array[Vector2] = []
	var starts: Array = data.get("street_starts", [])
	var streets: Array = data.cell_names
	for row in range(streets.size()):
		var start := float(starts[row]) if row < starts.size() else 0.0
		var end: float = start + float(data.segment) * streets[row].size()
		for x in range(ceili(start + 32), floori(end - 32), 64):
			var occupied := false
			for portal in portals.values():
				if portal.row == row and absf(float(portal.x) - x) < 58:
					occupied = true
					break
			if not occupied:
				slots.append(Vector2(x, row))
	var names := Rail.STATIONS.keys()
	names.sort()
	var index := 0
	for station_name in names:
		if portals.has(station_name):
			continue
		# Keep all network stops usable even before every portal has been authored.
		if index >= slots.size():
			break
		var at := slots[index]
		portals[station_name] = {"name": station_name, "x": at.x, "row": int(at.y)}
		index += 1
	return portals

static func station_node(station_name: String, portal: Dictionary, data: Dictionary) -> Station:
	var station := Station.new()
	station.name = station_name.replace(".", "·")
	station.station_name = station_name
	station.position = Vector2(portal.x, portal.row)
	station.map_icon_position = Rail.STATIONS.get(station_name, [Vector2.ZERO])[0]
	station.radiation = Rail.station_info(station_name).radiation
	station.customer_ids = PackedStringArray(portal.get("customers", []))
	for npc in data.get("npcs", []):
		if npc.get("station", data.get("loot_station")) == station_name and not station.customer_ids.has(npc.npc):
			station.customer_ids.append(npc.npc)
	return station
