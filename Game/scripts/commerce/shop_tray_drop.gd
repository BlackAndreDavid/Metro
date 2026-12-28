extends Control
## Drop zone attached to BuyTray (accepts source="shop") or SellTray (accepts source="locker").

var controller: Control
var expected_source := "shop"


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if controller == null or controller.is_animating():
		return false
	if not data is Dictionary: return false
	var source := str(data.get("source", ""))
	return source == expected_source or (expected_source == "locker" and source == "bag")


func _drop_data(_at: Vector2, data: Variant) -> void:
	if controller == null or not (data is Dictionary):
		return
	if expected_source == "shop":
		controller.queue_buy(str(data.get("kind", "")))
	else:
		controller.queue_sell(int(data.get("id", -1)))
