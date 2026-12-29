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
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture = texture
	tr.position = rect.position
	tr.size = rect.size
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


# These backing textures are larger than their cells. Apply the final size after ignoring the texture minimum.
func add_slot_art(parent: Control, art_name: String, path: String, bounds: Rect2) -> void:
	add_tex(parent, art_name, path, bounds).size = bounds.size

const GearLayout = preload("res://scripts/ui/equipment_layout.gd")
const SuitSlot = preload("res://scripts/ui/suit_cell_slot.gd")

func add_tool_keys(parent: Control, grid: Control, owner_home: Control) -> void:
	var cell: int = grid.cell_size
	var origin := grid.position
	var key_h := clampf(cell * 0.38, 42, 56)
	var suit := SuitSlot.new()
	suit.name = "SuitCellSlot"
	suit.home = owner_home
	suit.position = origin + Vector2(GearLayout.suit_x(cell), 0)
	suit.size = Vector2.ONE * cell
	suit.tooltip_text = "防护服电芯"
	parent.add_child(suit)
	add_slot_art(suit, "Cell", "res://assets/textures/ui_hud/hud_bag_cell.png", Rect2(Vector2.ZERO, suit.size))
	var icon := Helper.make_outlined_sprite(owner_home.state.ITEM_DEFINITIONS.suit_cell.texture, suit.size - Vector2(14,14), false, false, Color.WHITE, 2.5)
	icon.name = "Installed"
	icon.position += Vector2(7,7)
	icon.hide()
	suit.add_child(icon)
	for slot in [["Flashlight",0,1,"手电","1"],["Wrench",1,3,"扳手","2"],["SuitCell",4,1,"电芯","C"]]:
		var left := suit.position.x if slot[0] == "SuitCell" else origin.x + GearLayout.x(slot[1], cell)
		var box := Rect2(Vector2(left, origin.y), Vector2(cell * slot[2], cell))
		var guide := add_lbl(parent, slot[0]+"Hint", slot[3], box, "Medium", key_h * 0.72, 35, Color("fff0d8"), HORIZONTAL_ALIGNMENT_CENTER)
		guide.add_theme_constant_override("outline_size",4)
		guide.add_theme_color_override("font_outline_color", Color("392d47"))
		var key := Rect2(box.get_center().x-key_h*0.76, box.end.y+8, key_h*1.52, key_h)
		add_slot_art(parent, slot[0]+"Badge", "res://assets/textures/ui_hud/key_badge.png", key)
		add_lbl(parent, slot[0]+"Key", slot[4], key, "Bold", key_h*0.78, 0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

	# Label the pair below the slots so items never obscure the text.
	var center := origin.x + GearLayout.x(GearLayout.Rules.SPARE_X, cell) + cell
	var pocket := Rect2(center - key_h * 1.28, origin.y + cell + 8, key_h * 2.56, key_h)
	add_slot_art(parent, "PocketBadge", "res://assets/textures/ui_hud/key_badge.png", pocket)
	add_lbl(parent, "PocketTitle", "口袋", pocket, "Bold", key_h * 0.73, 0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

func refresh_tool_keys(parent: Control, state: RefCounted) -> void:
	var suit: Control = parent.get_node("SuitCellSlot")
	var replaced: bool = state.trip_active and suit.home.story.trip.get("cell_used", false)
	parent.get_node("SuitCellHint").visible = not replaced
	suit.get_node("Installed").visible = replaced
	parent.get_node("FlashlightHint").visible = state.equipped_flashlight().is_empty()
	parent.get_node("WrenchHint").visible = state.entry_at("pocket", Vector2i(1,0)).is_empty()

# Slot coordinates refer to the cell itself. Reuse the backpack frame and title art on both pages.
func make_battery_panel(parent: Control, origin: Vector2, pixels: int) -> Control:
	var panel := make_slot_panel(parent, origin, pixels, "BatteryPanel", "电池")
	panel.hide()
	return panel

func make_slot_panel(parent: Control, origin: Vector2, pixels: int, panel_name: String, title: String) -> Control:
	var panel := Control.new()
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = origin
	panel.size = Vector2.ONE * pixels
	parent.add_child(panel)
	var tag_width := maxf(158, pixels * 1.12)
	var tag := Rect2((pixels - tag_width) / 2.0, -78, tag_width, 59)
	var back := Rect2(-0.12 * pixels, -47, 1.24 * pixels, pixels * 1.12 + 47)
	add_slot_art(panel, "Frame", "res://assets/textures/ui_hud/hud_bag_bg.png", back)
	add_slot_art(panel, "Badge", "res://assets/textures/ui_hud/hud_bag_badge.png", tag)
	if panel_name == "BackpackPanel":
		tag = Rect2((pixels - 335) / 2.0, -116, 335, 122)
		var badge := panel.get_node("Badge") as TextureRect
		badge.texture = load("res://assets/textures/ui_prepare/badge_bag.png")
		badge.position = tag.position
		badge.size = tag.size
		add_lbl(panel, "Title", title, tag, "Medium", 60, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)
	else:
		add_lbl(panel, "Title", title, tag, "Medium", 36, 50, Color("eeeeee"), HORIZONTAL_ALIGNMENT_CENTER)
	return panel
