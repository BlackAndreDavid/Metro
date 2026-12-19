extends Marker2D
## A portal in the shared surface map. X is world distance; Y is the street index.
@export var station_name: String
@export var map_icon_position: Vector2
@export var customer_ids: PackedStringArray
@export var radiation: int

func portal() -> Dictionary:
	return {"name": station_name, "x": position.x, "row": int(position.y)}
