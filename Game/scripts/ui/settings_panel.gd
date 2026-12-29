extends CanvasLayer

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## PSD-faithful settings.psd overlay (modal content ONLY — no duplicate start backdrop!).

signal closed
signal return_requested

const TEX_DIR := "res://assets/textures/ui_settings/"
const LAYOUT_PATH := "res://content/settings_psd_layout.json"
const Helper = preload("res://scripts/ui/psd_ui_helper.gd")
const ViewportUI = preload("res://scripts/ui/psd_viewport_ui.gd")

@export var show_return_to_menu := true
var volume: HSlider
var fullscreen: CheckButton
var error_label: Label
var _full_lbl: Label


static func apply_saved_settings() -> void:
	var config := ConfigFile.new()
	if config.load("user://settings.cfg") != OK:
		return
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(float(config.get_value("audio", "volume", 1.0)), 0.0, 1.0)))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if config.get_value("display", "fullscreen", false) else DisplayServer.WINDOW_MODE_WINDOWED)


func _ready() -> void:
	SoundEvents.play("ui_panel_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layout := Helper.load_json(LAYOUT_PATH)
	var host := ViewportUI.new()
	host.name = "SettingsViewportHost"
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(host)
	var r := host.build_viewport(true)
	var tr := get_node_or_null("/root/SceneTransition")
	if tr != null:
		tr.fade_in_node(host, 0.20)
	preload("res://scripts/ui/ui_motion.gd").pop_in(r, 24.0, 0.97, 0.24)

	var dim := ColorRect.new()
	dim.size = Vector2(3840, 2160)
	dim.color = Color(0.05, 0.04, 0.08, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_child(dim)

	var pb := Helper.rect_from(layout.get("panel_bg", [857, 490, 2078, 1160]))
	host.add_tex(r, "PanelBg", TEX_DIR + "panel_bg.png", pb)
	var tb := Helper.rect_from(layout.get("title_badge", [921, 438, 623, 158]))
	host.add_tex(r, "TitleBadge", TEX_DIR + "title_badge.png", tb)
	host.add_lbl(r, "Title", "设置", tb, "Medium", 72.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var cb := Helper.rect_from(layout.get("close_btn", [2826, 476, 149, 86]))
	var cbg := host.add_tex(r, "CloseBg", TEX_DIR + "close_btn.png", cb)
	Helper.make_invisible_btn(r, "CloseTopBtn", cb, close, [cbg])

	host.add_lbl(r, "VolLbl", "主音量", Rect2(1085, 655, 420, 68), "Medium", 48.0, 100, Color("342b44"))
	var sr := Helper.rect_from(layout.get("slider_rect", [1081, 733, 1592, 51]))
	volume = HSlider.new()
	volume.name = "Volume"
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.01
	volume.position = sr.position
	volume.size = sr.size
	volume.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	var track := StyleBoxFlat.new()
	track.bg_color = Color("5a5a68")
	track.set_corner_radius_all(8)
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("342743")
	fill.set_corner_radius_all(8)
	fill.content_margin_top = 10
	fill.content_margin_bottom = 10
	volume.add_theme_stylebox_override("slider", track)
	volume.add_theme_stylebox_override("grabber_area", fill)
	volume.add_theme_stylebox_override("grabber_area_highlight", fill)
	r.add_child(volume)

	host.add_lbl(r, "FullLbl", "全屏模式", Rect2(1084, 824, 420, 68), "Medium", 48.0, 100, Color("342b44"))
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_full_lbl = host.add_lbl(r, "FullStateLbl", "开" if is_full else "关", Rect2(2520, 824, 160, 68), "Medium", 48.0, 100, Color("342b44"), HORIZONTAL_ALIGNMENT_RIGHT)
	fullscreen = CheckButton.new()
	fullscreen.name = "Fullscreen"
	fullscreen.position = Vector2(2460, 824)
	fullscreen.size = Vector2(220, 64)
	fullscreen.button_pressed = is_full
	fullscreen.modulate.a = 0.01
	r.add_child(fullscreen)

	error_label = host.add_lbl(r, "ErrorLabel", "", Rect2(1084, 1140, 1590, 68), "Medium", 36.0, 100, Color("b45309"), HORIZONTAL_ALIGNMENT_CENTER)

	var rb := Helper.rect_from(layout.get("return_btn", [1142, 1309, 746, 139]))
	if show_return_to_menu:
		var rbg := host.add_tex(r, "ReturnBg", TEX_DIR + "return_btn.png", rb)
		var rlbl := host.add_lbl(r, "ReturnLbl", "返回主菜单", rb, "Medium", 48.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
		Helper.make_invisible_btn(r, "ReturnBtn", rb, func(): return_requested.emit(), [rbg, rlbl])
		var wb := Helper.rect_from(layout.get("warn_badge", [1553, 1277, 337, 59]))
		host.add_tex(r, "WarnBadge", TEX_DIR + "warn_badge.png", wb)
		host.add_lbl(r, "WarnLbl", "会丢失未保存的进度！", wb, "Medium", 24.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var cfb := Helper.rect_from(layout.get("close_footer_btn", [1912, 1308, 746, 139]))
	var cfbg := host.add_tex(r, "CloseFooterBg", TEX_DIR + "wide_btn.png", cfb)
	var cflbl := host.add_lbl(r, "CloseFooterLbl", "关闭设置", cfb, "Medium", 48.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "CloseFooterBtn", cfb, close, [cfbg, cflbl])

	# Guarantee top-right close X button stays topmost
	r.move_child(r.get_node("CloseTopBtn"), -1)

	volume.value_changed.connect(func(value):
		AudioServer.set_bus_volume_db(0, linear_to_db(value))
		SoundEvents.play("ui_slider_tick")
		persist())
	fullscreen.toggled.connect(func(value):
		_full_lbl.text = "开" if value else "关"
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
		persist())


func persist() -> void:
	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("audio", "volume", volume.value)
	config.set_value("display", "fullscreen", fullscreen.button_pressed)
	var err := config.save("user://settings.cfg")
	error_label.text = "设置保存失败：" + error_string(err) if err != OK else ""


func close() -> void:
	SoundEvents.play("ui_close")
	closed.emit()
	var host := get_node_or_null("SettingsViewportHost")
	var target: CanvasItem = host.get_node_or_null("ViewportContainer") if host != null else null
	if target == null:
		target = host as CanvasItem
	if target != null and DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(target, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(queue_free)
	else:
		queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
