@tool
extends Node2D
## 地表原色、方向光、建筑遮挡和实灯。图像只提供材质颜色和透明轮廓。
const Lighting = preload("res://assets/shaders/yangpu_light.gdshader")
const WEATHER = ["晴", "阴", "小雨", "雾"]
# 五个等间距明度点。暗部参考背包和整备页的深紫标签，中间调接近面板蓝灰，高光留给纸白。
const STREET_TONES := [
	Color("080612"), Color("3c3651"), Color("6e769a"), Color("acb9dd"), Color("eef0f9")
]

@export_group("日照")
## 关闭后可检查原画。室内探索自带的压暗和手电筒仍由探索系统负责。
@export var lighting_enabled := true:
	set(value):
		lighting_enabled = value
		visible = value
## 光线每下降一个单位时水平移动的距离。负值从右侧入射。
@export_range(-1.8, 1.8, 0.01) var sun_slope := 0.7
@export_range(0, 2.0, 0.01) var sun_energy := 1.0
## 越低越接近冷灰色阶，1 保留原光照色彩。人物、局部灯光、拾取提示及手电独立处理。
@export_range(0, 1, 0.01) var street_saturation := 0.30
@export var base_tint := Color("fff1cc")
@export var shadow_tint := Color("7898a8")
@export_range(0, 1.5, 0.01) var shadow_strength := 1.0
@export_range(0, 2, 0.01) var haze := 1.0
@export_range(0, 2, 0.01) var breeze := 0.65
@export_group("街道")
@export_enum("公房", "学校办公", "厂房", "商场", "医院") var facade_style := 0
@export var local_lamps := true
## 游戏跟随车厢天气。预览选项可在编辑器与运行时强制指定。
@export_enum("跟随游戏:-1", "晴:0", "阴:1", "小雨:2", "雾:3") var weather_override := -1

var _fx: ShaderMaterial
var _parameters := {}
var _street: Node2D
var _active_room: Node2D
var _below := false

func _ready() -> void:
	_street = get_parent() as Node2D
	_fx = ShaderMaterial.new()
	_fx.shader = Lighting
	_fx.set_shader_parameter(&"street_tones", PackedColorArray(STREET_TONES))
	material = _fx
	visible = lighting_enabled
	set_process(Engine.is_editor_hint())
	_sync(0)
	queue_redraw()

func _draw() -> void:
	# Leave the HUD, pickups and existing flashlight pass above the street.
	draw_rect(Rect2(-400, -410, 5700, 2650), Color.WHITE)

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() or not is_visible_in_tree(): return
	var building := _street.get_node_or_null("Middle/建筑1") as Node2D
	_active_room = building if building != null and building.get("preview_interior") else null
	_sync(0)

func update_exploration(weather: String, hero: Node2D, room: Node2D, garage: Node2D) -> void:
	if not lighting_enabled: return
	_active_room = room
	_below = garage != null
	_param(&"feet", hero.position)
	var art := hero.get_node_or_null("Art") as Sprite2D
	if art != null and art.texture != null:
		_param(&"actor_atlas", art.texture)
		_param(&"actor_bounds", _sprite_bounds(art, hero.position))
		_param(&"frame", Vector4(art.frame_coords.x, art.frame_coords.y, art.hframes, art.vframes))
		_param(&"flipped", art.flip_h)
	_sync(maxi(WEATHER.find(weather), 0))

func _param(key: StringName, value: Variant) -> void:
	if _parameters.get(key) == value: return
	_parameters[key] = value
	_fx.set_shader_parameter(key, value)

func _sprite_bounds(sprite: Sprite2D, offset: Vector2) -> Vector4:
	var bounds := sprite.transform * sprite.get_rect()
	var origin := offset + bounds.position
	return Vector4(origin.x, origin.y, bounds.size.x, bounds.size.y)

func _sync(weather: int) -> void:
	if not is_instance_valid(_street): return
	_param(&"weather", weather_override if weather_override >= 0 else weather)
	_param(&"sun_slope", sun_slope)
	_param(&"sun_energy", sun_energy)
	_param(&"street_saturation", street_saturation)
	_param(&"sun_color", base_tint)
	_param(&"cool", shadow_tint)
	_param(&"shadow_power", shadow_strength)
	_param(&"mist", haze)
	_param(&"wind", breeze)
	_param(&"facade", facade_style)
	_param(&"below", _below)
	_param(&"in_room", _active_room != null)
	var floor_y: float = _street.get("floor_y")
	_param(&"floor_y", floor_y)
	var middle := _street.get_node_or_null("Middle") as Node2D
	if middle == null: return
	for i in 5:
		var tree := middle.get_node_or_null("树%d" % (i + 1)) as Sprite2D
		var box := Vector4.ZERO
		if tree != null and tree.visible and tree.texture != null:
			box = _sprite_bounds(tree, middle.position)
			_param("leaves%d" % i, tree.texture)
		_param("tree%d" % i, box)
	var building := middle.get_node_or_null("建筑1") as Node2D
	var shop := middle.get_node_or_null("沿街商铺") as Node2D
	if shop != null: _param(&"shop_door", middle.position + shop.position)
	var in_shop := _active_room != null and _active_room == shop
	_param(&"in_shop", in_shop)
	if building != null:
		_param(&"door", middle.position + building.position)
		# Only actual silhouettes in the middle plane can catch canopy shadows.
		var wall := building.get_node_or_null("Exterior/外立面") as Sprite2D
		if wall != null and wall.texture != null:
			_param(&"primary_tex", wall.texture)
			_param(&"primary_box", _sprite_bounds(wall, middle.position + building.position))
	for i in 3:
		var block := middle.get_node_or_null("街坊%d" % (i + 1)) as Sprite2D
		var rect := Vector4.ZERO
		if block != null and block.visible and block.texture != null:
			_param("block_tex%d" % i, block.texture)
			rect = _sprite_bounds(block, middle.position)
		_param("block_box%d" % i, rect)
	var entry := middle.get_node_or_null("地库入口") as Node2D
	if entry != null: _param(&"ramp", middle.position + entry.position)
	var station := middle.get_node_or_null("地铁站") as Node2D
	if station != null: _param(&"exit_gate", middle.position + station.position)
	var basement := middle.get_node_or_null("地库") as Node2D
	# 没有地库时让剖面起点落在画面下方。原点会把左半条街按地下室打光。
	_param(&"garage_origin", middle.position + basement.position if basement != null else Vector2(0, 100000))
	for lamp in get_children():
		if lamp is not PointLight2D: continue
		var enabled_here := local_lamps
		if lamp.name == &"室内灯": enabled_here = local_lamps and _active_room == building and building != null
		if lamp.name == &"柜台灯": enabled_here = local_lamps and in_shop
		if lamp.enabled != enabled_here: lamp.enabled = enabled_here
		# Each beam follows its native light when moved in the inspector.
		var p: Vector2 = lamp.position
		var focus := Vector4(p.x, p.y, lamp.texture_scale, lamp.energy if enabled_here and lamp.visible else 0.0)
		match lamp.name:
			&"柜台灯": _param(&"shop_lamp", focus)
			&"室内灯": _param(&"desk_lamp", focus)
			&"出口灯": _param(&"stair_lamp", focus)
			&"车库顶灯": _param(&"bay_lamp", focus)
			&"检修灯": _param(&"service_lamp", focus)
			&"站口灯": _param(&"gate_lamp", focus)
			&"坡道灯": _param(&"slope_lamp", focus)
