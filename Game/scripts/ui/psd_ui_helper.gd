extends RefCounted
## Shared PSD-faithful typography, outline sprite, and layout JSON helpers.

const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.ttf"
const FONT_MED := "res://assets/fonts/NotoSansSC-Medium.ttf"
const FONT_REG := "res://assets/fonts/NotoSansSC-Regular.ttf"
const OUTLINE_SHADER := preload("res://assets/shaders/shop_item_outline.gdshader")
const HARD_LIGHT_SHADER := preload("res://assets/shaders/hard_light_box.gdshader")
const JuicyFX = preload("res://scripts/ui/juicy_button_fx.gd")


static func make_font(weight: String, size_px: float, tracking_em_1000: int) -> FontVariation:
	var fv := FontVariation.new()
	var path := FONT_REG
	if weight == "Bold":
		path = FONT_BOLD
	elif weight == "Medium":
		path = FONT_MED
	fv.base_font = load(path) as Font
	fv.spacing_glyph = roundi(size_px * float(tracking_em_1000) / 1000.0)
	return fv


static func load_json(path: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var cache := tree.root.get_node_or_null("UiAssetCache")
		if cache != null and cache.has_method("get_json"):
			return cache.get_json(path)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func rect_from(arr: Array) -> Rect2:
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


static func set_label(lbl: Label, weight: String, size_px: float, tracking: int, color: Color) -> void:
	lbl.add_theme_font_override("font", make_font(weight, size_px, tracking))
	lbl.add_theme_font_size_override("font_size", roundi(size_px))
	lbl.add_theme_color_override("font_color", color)


static func make_invisible_btn(parent: Control, node_name: String, bounds: Rect2, cb: Callable, visual_targets: Array = []) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.position = bounds.position
	btn.size = bounds.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(1, 1, 1, 0.08)
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	if cb.is_valid():
		btn.pressed.connect(cb)
	parent.add_child(btn)
	# Automatically attach juicy hover-lift + brighten feedback to matched visual siblings (or self)
	if not visual_targets.is_empty():
		JuicyFX.bind(btn, visual_targets, 6.0, 1.045, 1.13)
	return btn


static func make_outlined_sprite(tex: Texture2D, sz: Vector2, rotated: bool = false, mirrored: bool = false, outline_col: Color = Color.WHITE, outline_px: float = 3.0, alpha: float = 1.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size = sz
	tr.pivot_offset = sz * 0.5
	if rotated:
		tr.rotation = PI * 0.5
		tr.size = Vector2(sz.y, sz.x)
		tr.position = (sz - tr.size) * 0.5
		tr.pivot_offset = tr.size * 0.5
	tr.flip_h = mirrored
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	mat.set_shader_parameter("outline_color", outline_col)
	mat.set_shader_parameter("outline_px", outline_px)
	mat.set_shader_parameter("item_alpha", alpha)
	tr.material = mat
	return tr
