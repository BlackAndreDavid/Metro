extends RefCounted

const Content = preload("res://scripts/content/content_registry.gd")
const Rail = preload("res://scripts/cabin_map.gd")
const Station = preload("res://scripts/exploration/station.gd")
const SceneLayout = preload("res://scripts/exploration/scene_layout.gd")

static func level(world_seed: int, day: int) -> Dictionary:
	var config: Dictionary = Content.registry().get("shared_map", {})
	var path: String = config.get("level", "")
	var data := Content.read_json(path)
	if data.is_empty():
		data = Content.read_json("res://content/levels/postal.json")
	var layout_path: String = config.get("layout", "")
	if not layout_path.is_empty() and ResourceLoader.exists(layout_path, "PackedScene"):
		var layout := load(layout_path) as PackedScene
		SceneLayout.apply(data, layout)
	return Content.expand_loot(data, "shared", world_seed, day)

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
