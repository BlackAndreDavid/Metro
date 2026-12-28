extends Control
## The installed cell uses the suit timer, never an extra inventory item.
var home: Control

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data == home.selection and home.story.can_swap_cell(data)

func _drop_data(at: Vector2, data: Variant) -> void:
	if _can_drop_data(at, data):
		home.story.swap_cell(data)
