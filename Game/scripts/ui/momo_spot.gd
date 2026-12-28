extends Node2D
## 原点在双手之间的座面上，Body 以这个点为中心缩放。
@export_range(20, 1500, 10) var talk_distance := 420.0
@export var event_name := "momo"
@export var highlight := Color("ffdd86")
@export var idle := Color.WHITE
@export var hint := "E  交谈"
var nearby := false

func _ready() -> void:
	hide()
	var body: Sprite2D = $Body
	var glow: Sprite2D = $Glow
	body.modulate = idle
	glow.texture = body.texture
	glow.transform = body.transform
	glow.offset = body.offset
	glow.material.set_shader_parameter("outline_color", highlight)

func update_range(player_x: float, moved_in: bool, available: bool, nickname: String) -> void:
	visible = moved_in
	nearby = visible and available and absf(player_x - position.x) <= talk_distance
	$Prompt.visible = nearby
	$Glow.visible = nearby
	$Prompt.text = hint + "  " + nickname
