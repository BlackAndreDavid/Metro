extends "res://scripts/ui/psd_viewport_ui.gd"
## PSD-faithful 3840x2160 start.psd main menu.

const TEX_DIR := "res://assets/textures/ui_start/"
const LAYOUT_PATH := "res://content/start_psd_layout.json"
const SAVE_SELECTION = preload("res://scenes/ui/save_select.tscn")


func _ready() -> void:
	preload("res://scripts/ui/settings_panel.gd").apply_saved_settings()
	var layout := Helper.load_json(LAYOUT_PATH)
	var r := build_viewport(false)
	add_tex(r, "StartBg", TEX_DIR + "start_bg.png", Rect2(0, 0, 3840, 2160))

	var btn_rects: Array = layout.get("buttons", [
		[2240, 1350, 896, 204],
		[2240, 1569, 896, 204],
		[2240, 1788, 896, 204],
	])
	var specs := [
		["Start", "开始游戏", _goto_saves],
		["Settings", "设置", show_settings],
		["Quit", "退出游戏", func(): get_tree().quit()],
	]
	for i in range(specs.size()):
		var br := Helper.rect_from(btn_rects[i])
		var bg := add_tex(r, str(specs[i][0]) + "Bg", TEX_DIR + "menu_btn.png", br)
		var lbl := add_lbl(r, str(specs[i][0]) + "Lbl", str(specs[i][1]), br, "Bold", 72.0, 25, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
		Helper.make_invisible_btn(r, str(specs[i][0]) + "Btn", br, specs[i][2], [bg, lbl])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var transition := get_node_or_null("/root/SceneTransition")
		if transition != null:
			transition.preload_cabin_assets()


func _goto_saves() -> void:
	var tr := get_node_or_null("/root/SceneTransition")
	if tr != null:
		tr.fade_to_scene("res://scenes/ui/save_select.tscn", 0.22, SAVE_SELECTION)
	else:
		get_tree().change_scene_to_packed(SAVE_SELECTION)


func show_settings() -> void:
	if has_node("SettingsPanel"):
		return
	var panel := preload("res://scenes/ui/settings_panel.tscn").instantiate()
	panel.show_return_to_menu = false
	add_child(panel)
