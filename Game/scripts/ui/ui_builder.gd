extends Control

const TEXT := Color("f6f5f7")
const MUTED := Color("cbc7cf")
const AMBER := Color("efd493")
const MINT := Color("b4ddcf")
const DARK := Color("303038")
const BORDER := Color("827d88")

func style(fill: Color, edge: Color, width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	return box

func put(parent: Control, node: Control, bounds: Rect2) -> void:
	node.position = bounds.position
	node.size = bounds.size
	parent.add_child(node)

func plate(parent: Control, bounds: Rect2, color: Color, edge: Color = Color.TRANSPARENT) -> Panel:
	var block := Panel.new()
	block.mouse_filter = MOUSE_FILTER_IGNORE
	block.add_theme_stylebox_override("panel", style(color, edge))
	put(parent, block, bounds)
	return block

func label(parent: Control, message: String, bounds: Rect2, pixels: int, color: Color = TEXT, alignment: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var node := Label.new()
	if wrap:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.text = message
	node.horizontal_alignment = alignment
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", pixels)
	node.add_theme_color_override("font_color", color)
	put(parent, node, bounds)
	return node

func wrapped(parent: Control, message: String, bounds: Rect2, pixels: int, color: Color = TEXT) -> Label:
	var node := label(parent, message, bounds, pixels, color, HORIZONTAL_ALIGNMENT_LEFT, true)
	node.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return node

func button_style(node: Button, prominent: bool = false) -> void:
	var fill := Color("654a7d") if prominent else Color("4a494f")
	node.add_theme_stylebox_override("normal", style(fill, Color("d3b2ed") if prominent else BORDER))
	node.add_theme_stylebox_override("hover", style(Color("766185"), Color("e2d3ee")))
	node.add_theme_stylebox_override("pressed", style(Color("553971"), Color("e2d3ee")))
	node.add_theme_stylebox_override("disabled", style(Color("39393e"), Color("5a5960")))
	node.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, Color("dbc0ef"), 2))
	node.add_theme_color_override("font_color", TEXT)
	node.add_theme_color_override("font_hover_color", TEXT)
	node.add_theme_color_override("font_disabled_color", Color("b3aeb7"))
	node.add_theme_font_size_override("font_size", 16)
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func action(parent: Control, caption: String, bounds: Rect2, callback: Callable, prominent: bool = false) -> Button:
	var node := Button.new()
	node.text = caption
	button_style(node, prominent)
	if bounds.size.y < 32:
		node.add_theme_font_size_override("font_size", 14)
	node.pressed.connect(callback)
	put(parent, node, bounds)
	return node

func invisible_action(parent: Control, area: Rect2, callback: Callable) -> Button:
	var hit := action(parent, "", area, callback)
	hit.focus_mode = Control.FOCUS_NONE
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", style(Color(AMBER, 0.1), Color(AMBER, 0.85), 2))
	hit.add_theme_stylebox_override("pressed", style(Color(AMBER, 0.18), AMBER, 2))
	return hit

func overlay(parent: Control, color: Color) -> void:
	var blocker := ColorRect.new()
	blocker.color = color
	blocker.mouse_filter = MOUSE_FILTER_STOP
	put(parent, blocker, Rect2(0, 0, 1280, 720))

