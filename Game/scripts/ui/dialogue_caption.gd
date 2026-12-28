@tool
extends Control
## 游戏时按角色脚底放置。取消跟随会保留 2D 视图中 Caption 的位置。
@export var follow_actor := true
@export_range(0,240,1) var side_gap := 140.0
@export_range(0,600,1) var above_feet := 304.0
@export_range(0,64,1) var cut_corner := 16.0
@export var margin := 34.0

@onready var box: Control = $Caption
var authored: Rect2
var right_side := true

func _ready() -> void:
	authored = box.get_rect()
	box.resized.connect(_outline)
	_outline()

func _outline() -> void:
	var w := box.size.x
	var h := box.size.y
	$Caption/Glass.polygon = PackedVector2Array([Vector2.ZERO,Vector2(w,0),Vector2(w,h-cut_corner),Vector2(w-cut_corner,h),Vector2(0,h)])
	$Caption/Continue.position = Vector2(w - 40, h * 0.52)

func follow(feet: Vector2, surface: bool) -> void:
	if not follow_actor: return
	# Use a dead band so small reversals near the center don't swap sides.
	if feet.x < 598: right_side = true
	elif feet.x > 682: right_side = false
	var room := size.x - feet.x if right_side else feet.x
	var width := minf(authored.size.x, room - margin - side_gap)
	box.size.x = maxf(396, width)
	var x := feet.x + side_gap if right_side else feet.x - side_gap - box.size.x
	var y := feet.y - above_feet
	var top := 264.0 if surface and x + width > 1030 else 70.0
	box.position = Vector2(clampf(x,margin,size.x-margin-box.size.x),clampf(y,top,(490 if surface else 624)-box.size.y)).round()
