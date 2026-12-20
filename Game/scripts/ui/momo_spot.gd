extends Node2D
## 脚下原点与 Player 同一坐标系。替换 Body 的子节点即可更换美术。
@export var preview_before_move_in := true
@export_range(20, 1500, 10) var talk_distance := 420.0
@export var event_name := "momo"
@export var highlight := Color("ffdd86")
@export var idle := Color("9283a7")
@export var hint := "E  交谈"
var nearby := false

func update_range(player_x: float, moved_in: bool, available: bool, nickname: String) -> void:
	visible = moved_in or preview_before_move_in
	nearby = visible and available and absf(player_x - position.x) <= talk_distance
	$Body.modulate = highlight if nearby else idle
	$Prompt.visible = nearby
	$Glow.visible = nearby
	$Prompt.text = hint + "  " + nickname
