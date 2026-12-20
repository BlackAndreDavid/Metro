@tool
extends Node2D
## The feet sit at the scene origin. Street instances are editor previews until activated.

const START := 1
const WALK := 13
const STOP := 43
const FPS := 30.0

enum Phase { IDLE, STARTING, WALKING, PLANT, STOPPING, RETURNING }

@export_group("Movement")
## Street units per second. The defaults preserve the previous authored street speed.
@export_range(0.0, 2000.0, 0.1, "or_greater") var walk_speed := 310.2
@export_range(0.0, 2000.0, 0.1, "or_greater") var run_speed := 465.3

@export_group("Animation")
## Multiplier for the start, walk and stop animations from the character preview project.
@export_range(0.1, 4.0, 0.01, "or_greater") var animation_speed := 1.0

@export_group("Suit Textures")
## 10 columns by 6 rows, with the same frame order as the original suit atlas.
@export var normal_suit_texture: Texture2D:
	set(value):
		normal_suit_texture = value
		_update_editor_preview()
@export var advanced_suit_texture: Texture2D:
	set(value):
		advanced_suit_texture = value
		_update_editor_preview()
@export_enum("普通防护服", "高级防护服") var preview_suit := 0:
	set(value):
		preview_suit = value
		_update_editor_preview()

var phase := Phase.IDLE
var tick := 0.0
var plant_on_right := false
@onready var art: Sprite2D = $Art
@onready var interaction_shape: CollisionShape2D = $InteractionBody/Shape

func _ready() -> void:
	if Engine.is_editor_hint():
		_update_editor_preview()
	else:
		hide()

func _update_editor_preview() -> void:
	if Engine.is_editor_hint() and art != null:
		_apply_suit_texture(preview_suit == 1)

func _apply_suit_texture(advanced: bool) -> void:
	var selected := advanced_suit_texture if advanced else normal_suit_texture
	if selected == null:
		selected = normal_suit_texture if advanced else advanced_suit_texture
	art.texture = selected

func activate(advanced: bool) -> void:
	_apply_suit_texture(advanced)
	reset_pose()
	show()

func place(at: Vector2, direction: float) -> void:
	position = at
	art.flip_h = direction < 0.0

func reset_pose() -> void:
	phase = Phase.IDLE
	tick = 0.0
	art.frame = 0

## Use the displacement after collision checks to avoid stepping in place at a wall.
func advance_motion(delta: float, moving: bool, running: bool) -> void:
	var animation_step := delta * FPS * animation_speed
	var stride := animation_step * 1.22 * (1.5 if running else 1.0)
	var settle := animation_step * 1.65
	if moving:
		match phase:
			Phase.IDLE, Phase.RETURNING:
				phase = Phase.STARTING
			Phase.PLANT:
				phase = Phase.WALKING
			Phase.STOPPING:
				# Rewind to the authored left contact before resuming.
				tick = maxf(0.0, tick - settle)
				if tick <= 0.0:
					tick = 15.0
					phase = Phase.WALKING
		if phase == Phase.STARTING:
			tick += stride
			if tick >= 12.0:
				tick = fmod(tick - 12.0, 30.0)
				phase = Phase.WALKING
		elif phase == Phase.WALKING:
			tick = fmod(tick + stride, 30.0)
	else:
		match phase:
			Phase.STARTING:
				phase = Phase.RETURNING
			Phase.WALKING:
				# Walk 15 matches stop 0. Walk 0 matches the end of start.
				# Settle on the closer foot contact.
				plant_on_right = tick < 7.5 or tick >= 22.5
				phase = Phase.PLANT
		match phase:
			Phase.PLANT:
				var target := 15.0
				if plant_on_right:
					target = 30.0 if tick > 15.0 else 0.0
				tick = move_toward(tick, target, settle * 1.3)
				if is_equal_approx(tick, target):
					phase = Phase.RETURNING if plant_on_right else Phase.STOPPING
					tick = 12.0 if plant_on_right else 0.0
			Phase.RETURNING:
				tick -= settle
				if tick <= 0.0:
					reset_pose()
			Phase.STOPPING:
				tick += settle
				if tick >= 15.0:
					reset_pose()
	match phase:
		Phase.IDLE: art.frame = 0
		Phase.STARTING, Phase.RETURNING: art.frame = START + clampi(int(tick), 0, 12)
		Phase.WALKING, Phase.PLANT: art.frame = WALK + int(tick) % 30
		Phase.STOPPING: art.frame = STOP + clampi(int(tick), 0, 14)
