extends Resource

## Line numbers listed here are disabled in both the map and the path finder.
@export var disconnected_lines: PackedInt32Array

func connected(line_number: int) -> bool:
	return line_number not in disconnected_lines
