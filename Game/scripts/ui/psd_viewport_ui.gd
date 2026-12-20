extends Control
## Base helper providing a 3840x2160 supersampled SubViewport (opaque or transparent overlay).

const DOWNSCALE_SHADER := preload("res://assets/shaders/supersample_downscale.gdshader")
const Helper = preload("res://scripts/ui/psd_ui_helper.gd")

var vp_container: SubViewportContainer
var vp: SubViewport
var root3840: Control


func build_viewport(transparent: bool = true) -> Control:
	if root3840 != null:
		return root3840
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP if transparent else Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	vp_container = SubViewportContainer.new()
	vp_container.name = "ViewportContainer"
	vp_container.position = Vector2.ZERO
	vp_container.size = Vector2(3840, 2160)
	vp_container.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
	vp_container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vp_container.mouse_filter = Control.MOUSE_FILTER_PASS
	var dmat := ShaderMaterial.new()
	dmat.shader = DOWNSCALE_SHADER
	dmat.set_shader_parameter("source_size", Vector2(3840, 2160))
	vp_container.material = dmat
	add_child(vp_container)

	vp = SubViewport.new()
	vp.name = "Viewport"
	vp.size = Vector2i(3840, 2160)
	vp.transparent_bg = transparent
	vp.handle_input_locally = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp_container.add_child(vp)

	root3840 = Control.new()
	root3840.name = "Root3840"
	root3840.size = Vector2(3840, 2160)
	root3840.mouse_filter = Control.MOUSE_FILTER_PASS
	root3840.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vp.add_child(root3840)
	return root3840


func add_tex(parent: Control, node_name: String, path: String, rect: Rect2) -> TextureRect:
	return add_texture(parent, node_name, load(path) as Texture2D, rect)


func add_texture(parent: Control, node_name: String, texture: Texture2D, rect: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = node_name
	tr.texture = texture
	tr.position = rect.position
	tr.size = rect.size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func add_panel_close(parent: Control, panel: Rect2, callback: Callable) -> void:
	# The charging PSD defines the common corner offset and hit area.
	var layout := Helper.load_json("res://content/charging_psd_layout.json")
	var reference := Helper.rect_from(layout.get("panel_bg", [1595, 581, 1034, 581]))
	var bounds := Helper.rect_from(layout.get("close_btn", [2542, 583, 106, 63]))
	bounds.position += Vector2(panel.end.x - reference.end.x, panel.position.y - reference.position.y)
	var bg := add_tex(parent, "CloseBg", "res://assets/textures/ui_charging/close_btn.png", bounds)
	Helper.make_invisible_btn(parent, "CloseBtn", bounds, callback, [bg])


func add_lbl(parent: Control, node_name: String, text_str: String, rect: Rect2, weight: String, size_px: float, tracking: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.name = node_name
	lbl.text = text_str
	lbl.position = rect.position
	lbl.size = rect.size
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Helper.set_label(lbl, weight, size_px, tracking, color)
	parent.add_child(lbl)
	return lbl
