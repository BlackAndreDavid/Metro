extends SceneTree
## Launch in an isolated project with --headless --script ../test/cases/test_yangpu_lighting.gd.
const Native = preload("res://scripts/exploration/authored_surface.gd")
const Rig = preload("res://scripts/exploration/street_lighting.gd")
const District = preload("res://scenes/exploration/authored/street_district.tres")
const STOPS := ["四平路", "同济大学", "国权路", "复旦大学", "五角场", "江湾体育场", "抚顺路", "江浦路"]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	await process_frame
	home.state.account = 2000
	check(home.state.station == "四平路", "new game starts at Siping Road")
	home.state.installed_charge = 100
	home.state.car_power = 300
	home.use_hotspot("gear")
	home.choose_gear("heavy", true)
	home.confirm_departure()
	await process_frame
	var scene := home.surface_block as Native
	if scene == null:
		push_error("Cannot enter the authored district")
		quit(1)
		return
	scene.set_process(false)
	check(District.issues().is_empty() and scene.warnings.is_empty(), "unique room keys, minimap cells and valid links")
	var buildings := {}
	for station in STOPS:
		var entrance = scene.station_nodes.get(station)
		check(entrance != null, station + " has a registered exit")
		if entrance == null: continue
		var street = entrance.get_parent().get_parent()
		scene.change_street(street, entrance.arrival(street))
		var rig := street.get_node("街景光照") as Rig
		var building = street.get_node_or_null("Middle/建筑1")
		var entry = street.get_node("Middle/地库入口")
		var texture: Texture2D = street.get_node("Middle/院外楼群").texture if station == "江浦路" else building.get_node("Exterior/外立面").texture
		check(texture.resource_path.ends_with(".svg") and not buildings.has(texture), station + " has an independent vector facade")
		buildings[texture] = true
		check(scene.player_feet_y() == street.floor_y and rig != null, station + " lands at ground level")
		var fx := rig.material as ShaderMaterial
		var saturation := rig.street_saturation
		check(fx.get_shader_parameter("street_tones") == PackedColorArray(Rig.STREET_TONES), station + " loads the shared cool palette")
		check(saturation < 1.0 and is_equal_approx(fx.get_shader_parameter("street_saturation"), saturation), station + " grades the street")
		rig.street_saturation = 1.0
		scene.refresh_scene()
		check(is_equal_approx(fx.get_shader_parameter("street_saturation"), 1.0), station + " restores the original palette")
		rig.street_saturation = saturation
		scene.refresh_scene()
		check(fx.get_shader_parameter("weather") == Rig.WEATHER.find(home.state.weather()), station + " follows cabin weather")
		rig.weather_override = 3
		rig.sun_slope = -0.88
		scene.refresh_scene()
		check(fx.get_shader_parameter("weather") == 3 and is_equal_approx(fx.get_shader_parameter("sun_slope"), -0.88), "fog and reverse sun")
		rig.lighting_enabled = false
		check(not rig.is_visible_in_tree() and not rig.get_node("站口灯").is_visible_in_tree(), "master disables shader and point lights")
		rig.lighting_enabled = true
		rig.local_lamps = false
		scene.refresh_scene()
		check(not rig.get_node("坡道灯").enabled and fx.get_shader_parameter("slope_lamp").w == 0.0, "local switch disables both beam and source")
		rig.local_lamps = true
		if station == "江浦路":
			check(building == null and not rig.has_node("室内灯"), "old clinic cutaway and lamp removed")
			scene.player_x = street.get_node("Middle/进入新华医院").position.x
			scene.interact()
			check(scene.inside == null and scene.current_street.identity() == "street_xh_yard" and scene.is_bright(), "gate opens outdoor courtyard")
			scene.player_x = scene.current_street.get_node("Middle/返回江浦路").position.x
			scene.interact()
			check(scene.current_street == street and not fx.get_shader_parameter("in_room"), "return to street daylight")
		else:
			scene.player_x = building.position.x
			scene.interact()
			check(scene.inside == building and fx.get_shader_parameter("in_room") and rig.get_node("室内灯").enabled, station + " enters cutaway")
			scene.player_x = building.position.x
			scene.interact()
			check(scene.inside == null and not rig.get_node("室内灯").enabled, station + " leaves cutaway")
		var shop = street.get_node("Middle/沿街商铺")
		scene.player_x = shop.position.x
		scene.interact()
		check(scene.inside == shop and fx.get_shader_parameter("in_shop") and rig.get_node("柜台灯").enabled, station + " shop is interactive")
		scene.player_x = shop.position.x + shop.get_node("Interior/出口").position.x
		scene.interact()
		check(scene.inside == null and not rig.get_node("柜台灯").enabled, station + " shop restores daylight")
		scene.player_x = entry.position.x
		scene.interact()
		var basement = scene.active_garage
		check(basement != null and scene.shade.visible and fx.get_shader_parameter("below"), station + " basement accepts flashlight")
		if basement == null: continue
		check(not scene.is_bright() and scene.lighting.get_shader_parameter("ambient_light") <= 0.025, station + " garage stays dark outside the beam")
		home.state.flashlight_on = true
		scene.update_lighting()
		check(scene.lighting.get_shader_parameter("lamp_on"), station + " garage accepts the active beam")
		home.state.flashlight_on = false
		scene.update_lighting()
		check(not scene.lighting.get_shader_parameter("lamp_on") and scene.shade.visible, station + " switching off restores darkness")
		scene.player_x = basement.position.x + basement.get_node("Middle/地库出口").position.x
		scene.interact()
		check(scene.active_garage == null and not scene.shade.visible and not fx.get_shader_parameter("below"), station + " restores daylight")
	print("YANGPU_LIGHTING: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
