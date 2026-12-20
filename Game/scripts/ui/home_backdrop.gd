extends Control
## This layer moves scenery and furniture hit targets together; HUD stays fixed.
@export_range(0.0, 0.1) var max_offset_ratio := 0.1
@export_range(0.0, 1.0) var drag_sensitivity := 0.35
@export_range(0.0, 1.0) var background_parallax := 0.25
@export_range(1.0, 1000.0) var return_speed := 320.0
const HIGHLIGHTABLE = preload("res://scenes/items/highlightable_item.tscn")
var train_count := 1
var train_zoom := 1.0
var focused_carriage := 0
var return_target := Vector2.ZERO
var focus_anchor := Vector2.ZERO
var home_controller: Control
var offset := Vector2.ZERO
var dragging := false
var dragged := false
var press_position := Vector2.ZERO
var pending_action := Callable()
var interaction_enabled := true
var camera_locked := false
@onready var background: TextureRect = $Background
@onready var carriage: Control = $Carriage
@onready var player := $Carriage/Player

func _ready() -> void:
	# Also used beneath the single-car artwork and by the renovation editor.
	player.hide()
	mouse_filter = Control.MOUSE_FILTER_PASS
	_apply_offset()

func show_train_player(saved: Dictionary) -> void:
	player.walk_limits.y += (train_count - 1) * 972.0
	if saved.get("cars", 0) == train_count:
		player.position.x = saved.x
		player.art.flip_h = saved.left
		offset = saved.offset
		focus_anchor = saved.target
		return_target = saved.target
		_apply_offset()
	else:
		player.position.x += focused_carriage * 972.0
	player.show()
	camera_locked = not interaction_enabled
	if interaction_enabled:
		player.process_mode = Node.PROCESS_MODE_INHERIT

func capture_view() -> Dictionary:
	return {"cars": train_count, "x": player.position.x, "left": player.art.flip_h,
		"offset": offset, "target": return_target}

func bind_hotspot(button: Button, callback: Callable) -> void:
	# GUI input gates world dragging; ordinary HUD/settings buttons never pan.
	button.pressed.disconnect(callback)
	button.gui_input.connect(_hotspot_input.bind(callback))

func _hotspot_input(event: InputEvent, callback: Callable) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		start_drag(event.global_position, callback)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		callback.call()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		start_drag(event.global_position)

func start_drag(at: Vector2, callback: Callable = Callable()) -> void:
	if not interaction_enabled or camera_locked:
		return
	dragging = true
	dragged = false
	press_position = at
	pending_action = callback

func _input(event: InputEvent) -> void:
	if not dragging:
		return
	if event is InputEventMouseMotion:
		if event.global_position.distance_to(press_position) > 6.0:
			dragged = true
		if dragged:
			pan_by(event.relative * drag_sensitivity)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
		choose_nearest_carriage()
		var callback := pending_action
		pending_action = Callable()
		if not dragged and callback.is_valid():
			callback.call()

func pan_by(delta: Vector2) -> void:
	var limit := size * minf(max_offset_ratio, 0.1)
	offset = focus_anchor + (offset + delta - focus_anchor).clamp(-limit, limit)
	_apply_offset()

func _apply_offset() -> void:
	train_zoom = zoom_for_count()
	carriage.scale = Vector2.ONE * train_zoom
	carriage.position = size * 0.5 - Vector2(154 + 486 * train_count, 360) * train_zoom + offset
	background.position = Vector2(-256, -144) + offset * background_parallax

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		dragging = false
		pending_action = Callable()
		choose_nearest_carriage()

func _process(delta: float) -> void:
	if player.walking and not camera_locked and not dragging:
		# Interpolate between car centres and stop panning in the two end halves.
		var car := clampf((player.position.x - 640.0) / 972.0, 0.0, train_count - 1.0)
		focused_carriage = roundi(car)
		home_controller.focused_carriage = focused_carriage
		return_target = target_for_carriage(car)
		focus_anchor = return_target
	if not camera_locked and not dragging and not offset.is_equal_approx(return_target):
		offset = offset.move_toward(return_target, return_speed * delta)
		_apply_offset()

func configure_world(home: Control) -> void:
	train_count = home.state.carriage_count
	home_controller = home
	focused_carriage = clampi(home.focused_carriage, 0, train_count - 1)
	home.focused_carriage = focused_carriage
	focus_anchor = target_for_carriage(focused_carriage)
	return_target = focus_anchor
	offset = focus_anchor
	for index in range(1, train_count):
		var extra := TextureRect.new()
		extra.name = "Carriage%d" % (index + 1)
		extra.texture = $Carriage/Texture.texture
		extra.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		extra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		extra.position = Vector2(154 + index * 972, 144)
		extra.size = Vector2(972, 432)
		carriage.add_child(extra)
	var rail_layer:=Control.new()
	rail_layer.name="Rails";rail_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE;rail_layer.z_index=2
	carriage.add_child(rail_layer)
	for index in range(train_count):
		var rail:=TextureRect.new();rail.texture=preload("res://assets/textures/Rail.png")
		rail.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rail.position=Vector2(158+index*972,152);rail.size=Vector2(964,416);rail.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		rail_layer.add_child(rail)
	for index in range(train_count):
		add_fixture("储物柜", "locker", "locker.png", Rect2(208, 324, 122, 178), index)
		add_fixture("电脑", "computer", "laptop.png", Rect2(350, 388, 96, 70), index)
		add_fixture("充电", "charging", "charging.png", Rect2(451, 391, 68, 82), index)
		add_fixture("交易窗口", "trade", "trade_window_stroke.png", Rect2(540, 306, 152, 146), index)
		add_fixture("出发", "gear", "main_door.png", Rect2(722, 292, 128, 208), index)
		add_fixture("休息", "rest", "bed.png", Rect2(870, 407, 207, 98), index)
	_apply_offset()

func add_fixture(label: String, action: String, texture_name: String, rect: Rect2, car: int) -> void:
	var fixture = HIGHLIGHTABLE.instantiate()
	fixture.name = action.capitalize() if car == 0 else "%s%d" % [action.capitalize(), car + 1]
	carriage.add_child(fixture)
	fixture.position = rect.position + Vector2(car * 972, 0)
	fixture.size = rect.size
	fixture.z_index = 1
	fixture.set_item(load("res://assets/textures/ui_carriage/" + texture_name), label, self)
	fixture.automatic_hover = interaction_enabled
	fixture.hit_transparent_pixels = true
	if interaction_enabled:
		fixture.activated.connect(func():
			if action == "computer":
				home_controller.show_computer()
			elif action == "charging":
				home_controller.show_charger()
			else:
				home_controller.use_hotspot(action)
		)
	else:
		fixture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fixture.focus_mode = Control.FOCUS_NONE

func _open_trade() -> void:
	if is_instance_valid(home_controller) and home_controller.screen == "cabin":
		home_controller.use_hotspot("trade")

func zoom_for_count() -> float:
	# Keep adjacent centers closer than twice the 10% pan limit, allowing
	# a gentle drag to cross the midpoint and focus the neighboring car.
	return minf(0.25, 1120.0 / (972.0 * train_count)) if train_count > 1 else 1.0

func target_for_carriage(index: float) -> Vector2:
	return Vector2(((train_count - 1) * 0.5 - index) * 972.0 * zoom_for_count(), 0)

func choose_nearest_carriage() -> void:
	var nearest := focused_carriage
	var nearest_distance := offset.distance_squared_to(target_for_carriage(nearest))
	for index in range(train_count):
		var distance := offset.distance_squared_to(target_for_carriage(index))
		# Ties preserve the current carriage instead of oscillating.
		if distance < nearest_distance - 0.01:
			nearest = index
			nearest_distance = distance
	focused_carriage = nearest
	return_target = target_for_carriage(nearest)
	focus_anchor = return_target
	if is_instance_valid(home_controller):
		home_controller.focused_carriage = nearest
