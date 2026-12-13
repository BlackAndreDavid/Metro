extends Control
var enemy: RefCounted
var font: Font
func _draw() -> void:
	if enemy == null or enemy.awareness <= 0:
		return
	var top := -float(enemy.sprite().get("height", 32)) - 12
	draw_rect(Rect2(-30,top,60,5),Color("292738"))
	draw_rect(Rect2(-30,top,60*enemy.awareness/100,5),Color("e87b75") if enemy.alerted else Color("efc488"))
	if enemy.alerted:draw_string(font,Vector2(-4,top-3),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("ff9690"))
