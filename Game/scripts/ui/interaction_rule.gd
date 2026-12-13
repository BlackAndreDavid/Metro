@tool
extends Node

@export_enum("点击", "鼠标移入", "鼠标移出", "界面显示", "界面隐藏", "按钮按下", "按钮松开") var trigger := 0
@export_enum("仅动画", "打开", "关闭", "切换", "返回") var action := 0
@export var component: Control
@export var source_panel: Control
@export var target_panel: Control
@export var router: Node
@export var player: AnimationPlayer
@export var animation: StringName
@export var animation_first := true
var busy := false

func _ready() -> void:
	if Engine.is_editor_hint() or not is_instance_valid(component):
		return
	match trigger:
		0, 5, 6:
			if component is BaseButton:
				if trigger == 5:
					component.button_down.connect(run)
				elif trigger == 6:
					component.button_up.connect(run)
				else:
					component.pressed.connect(run)
		1: component.mouse_entered.connect(run)
		2: component.mouse_exited.connect(run)
		3, 4: component.visibility_changed.connect(_visibility_changed)

func _visibility_changed() -> void:
	if component.is_visible_in_tree() == (trigger == 3):
		call_deferred("run")

func run() -> void:
	if busy:
		return
	busy = true
	var can_play := is_instance_valid(player) and player.has_animation(animation)
	if not animation_first:
		apply_action()
	if can_play:
		player.play(animation)
		player.advance(0.0)
		if animation_first:
			var clip := player.get_animation(animation)
			if clip.loop_mode == Animation.LOOP_NONE:
				var origin := player
				var elapsed := 0.0
				while is_instance_valid(origin) and origin.is_playing() and origin.current_animation == animation and elapsed < clip.length + 1.0:
					await get_tree().process_frame
					elapsed += get_process_delta_time()
	if animation_first:
		apply_action()
	busy = false

func apply_action() -> void:
	if is_instance_valid(router) and router.has_method("apply"):
		router.apply(action, source_panel, target_panel)
