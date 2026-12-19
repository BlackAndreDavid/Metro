extends Control

@export_range(800, 2100, 1) var view_width := 1490.0
@export var travel_edges := Vector2(0, 1900)
@export var start_center := Vector2(1010, 525)
@export_range(0.1, 3.0, 0.05) var drag_speed := 1.0
@export_range(1.0, 30.0, 0.1) var easing := 11.0
## 小人在镜头中心左右各走出这段距离后，镜头才跟随。
@export_range(0, 500, 1) var camera_dead_zone := 90.0

var camera_x := 0.0
var target_x := 0.0
var dragging := false
@onready var art: Node2D = $Art
@onready var player := $Art/Player

func _ready() -> void:
	# Keep the full drawing accessible when editing the scene.
	clip_contents = true
	camera_x = follow_center(start_center.x)
	target_x = camera_x
	resized.connect(refresh_view)
	refresh_view()

func configure(home: Control) -> void:
	$Art/门/Hit.pressed.connect(home.use_hotspot.bind("gear"))
	$Art/柜子/Hit.pressed.connect(home.use_hotspot.bind("locker"))
	$Art/架子/Hit.pressed.connect(home.use_hotspot.bind("preparation"))
	$Art/电脑/Hit.pressed.connect(home.show_computer)
	$Art/窗户/Hit.pressed.connect(home.use_hotspot.bind("trade"))
	$Art/床/Hit.pressed.connect(home.use_hotspot.bind("rest"))

func clamp_center(at: float) -> float:
	if travel_edges.y - travel_edges.x <= view_width:
		return (travel_edges.x + travel_edges.y) / 2.0
	return clampf(at, travel_edges.x + view_width / 2.0, travel_edges.y - view_width / 2.0)

func follow_center(at: float) -> float:
	var x: float = player.position.x
	return clamp_center(clampf(at, x - camera_dead_zone, x + camera_dead_zone))

func capture_view() -> Dictionary:
	return {"x": player.position.x, "left": player.art.flip_h, "camera": camera_x, "target": target_x}

func restore_view(saved: Dictionary) -> void:
	if saved.is_empty() or saved.has("cars"):
		return
	player.position.x = saved.x
	player.art.flip_h = saved.left
	camera_x = clamp_center(saved.camera)
	target_x = clamp_center(saved.target)
	refresh_view()

func pan_by(pixels: float) -> void:
	target_x = clamp_center(target_x + pixels * drag_speed)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		accept_event()

func _input(event: InputEvent) -> void:
	if not dragging: return
	if event is InputEventMouseMotion:
		pan_by(-event.relative.x * view_width / maxf(size.x, 1.0))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false

func _process(delta: float) -> void:
	if player.walking and not dragging:
		target_x = follow_center(target_x)
	camera_x = lerpf(camera_x, target_x, 1 - exp(-easing * delta))
	refresh_view()

func refresh_view() -> void:
	var zoom := maxf(0.01, size.x / view_width)
	art.scale = Vector2.ONE * zoom
	art.position = size / 2.0 - Vector2(camera_x, start_center.y) * zoom
