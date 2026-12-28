extends Resource

## Line numbers listed here are disabled in both the map and the path finder.
@export var disconnected_lines: PackedInt32Array
## 封站截断两侧区间，保留底图坐标和旧存档站名。
@export var closed_stations: PackedStringArray

func connected(line_number: int) -> bool:
	return line_number not in disconnected_lines
