extends CharacterBody2D

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## 便装小人。原点在脚底，直接移动、等比缩放根节点即可。

@export_group("Movement")
## 每秒移动的车厢坐标单位。按下立即匀速行走，松开立即停住。
@export_range(0.0, 2000.0, 1.0, "or_greater") var walk_speed := 144.0
## 左、右墙的横坐标，以父节点为基准。左右相等时仅使用物理碰撞。
@export var walk_limits := Vector2.ZERO
@export_group("Animation")
## 只影响动作播放倍率，不改变位移速度。
@export_range(0.05, 4.0, 0.01, "or_greater") var animation_speed := 1.25

# V5 图集顺序：待机 48 帧（15 fps），起步 12、走路 30、停步 15 帧（30 fps）。
const START := 48
const WALK := 60
const STOP := 90
const CYCLE := 30.0
enum Phase { IDLE, STARTING, WALKING, PLANT, RETURNING, STOPPING }

var phase := Phase.IDLE
var tick := 0.0
var contact := 0.0
var walking := false
@onready var art: Sprite2D = $Art
@onready var hitbox: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	position.x = _bounded_x(position.x)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode in [KEY_LEFT, KEY_RIGHT]:
		# Walking with the arrows should not move focus between toolbar buttons.
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	walk(float(right) - float(left), delta)

func _bounded_x(x: float) -> float:
	if walk_limits.y <= walk_limits.x:
		return x
	# Use the editable shape in parent space, including its offset and the player's scale.
	var bounds := Rect2()
	if hitbox.shape and not hitbox.disabled:
		var basis := transform
		basis.origin = Vector2.ZERO
		bounds = basis * hitbox.transform * hitbox.shape.get_rect()
	var left := walk_limits.x - bounds.position.x
	var right := walk_limits.y - bounds.end.x
	return clampf(x, left, right) if left <= right else (left + right) * 0.5

func walk(axis: float, delta: float) -> void:
	var before := position.x
	var dx := _bounded_x(before + axis * walk_speed * delta) - before
	if not is_zero_approx(dx):
		# The cabin camera scales the whole Art layer. Physics expects a global motion.
		var motion := Vector2(dx, 0)
		var parent := get_parent() as CanvasItem
		if parent != null:
			motion = parent.get_global_transform().basis_xform(motion)
		move_and_collide(motion)
	walking = not is_equal_approx(before, position.x)
	SoundEvents.local(self, "cabin_step_loop", walking)
	if walking:
		art.flip_h = position.x < before
	_animate(delta * animation_speed * 30.0)

func _animate(step: float) -> void:
	# Only the pose settles after key release. The body never coasts.
	var transition := step * 2.0
	if walking:
		match phase:
			Phase.IDLE:
				phase = Phase.STARTING
				tick = 0.0
			Phase.RETURNING:
				phase = Phase.STARTING
			Phase.PLANT:
				phase = Phase.WALKING
			Phase.STOPPING:
				tick = maxf(0.0, tick - transition)
				if tick <= 0.0:
					phase = Phase.WALKING
					tick = 15.0
		if phase == Phase.STARTING:
			tick += transition
			if tick >= 12.0:
				phase = Phase.WALKING
				tick = fmod(tick - 12.0, CYCLE)
		elif phase == Phase.WALKING:
			tick = fmod(tick + step, CYCLE)
	else:
		if phase == Phase.STARTING:
			phase = Phase.RETURNING
		elif phase == Phase.WALKING:
			# Walk 0 matches the end of start. Walk 15 matches the start of stop.
			contact = snappedf(tick, 15.0)
			phase = Phase.PLANT
		match phase:
			Phase.IDLE:
				tick = fmod(tick + step * 0.5, START)
			Phase.PLANT:
				tick = move_toward(tick, contact, transition)
				if is_equal_approx(tick, contact):
					phase = Phase.STOPPING if contact == 15.0 else Phase.RETURNING
					tick = 0.0 if phase == Phase.STOPPING else 12.0
			Phase.RETURNING, Phase.STOPPING:
				tick += transition if phase == Phase.STOPPING else -transition
				if tick <= 0.0 or tick >= 15.0:
					phase = Phase.IDLE
					tick = 0.0
	match phase:
		Phase.IDLE: art.frame = int(tick)
		Phase.STARTING, Phase.RETURNING: art.frame = START + int(tick)
		Phase.WALKING, Phase.PLANT: art.frame = WALK + int(tick) % int(CYCLE)
		Phase.STOPPING: art.frame = STOP + int(tick)
