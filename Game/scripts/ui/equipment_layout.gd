extends RefCounted
## Lamp | wrench (3) | installed suit cell | two free pocket cells.
## Three one-third gaps and the suit cell add two visual columns only.
const Rules = preload("res://scripts/items/equipment_rules.gd")

static func pixels(width: float, columns: int) -> int:
	return floori(width / (columns + 2))

static func suit_x(cell: int) -> float:
	return Rules.SPARE_X * cell + roundf(2.0 * cell / 3.0)

static func x(column: int, cell: int) -> float:
	if column >= Rules.SPARE_X: return (column + 2) * cell
	if column >= Rules.WRENCH_X: return column * cell + roundf(cell / 3.0)
	return column * cell

static func column_at(pos: float, cell: int, columns: int) -> int:
	for column in columns:
		var start := x(column, cell)
		if pos >= start and pos < start + cell: return column
	return -1
