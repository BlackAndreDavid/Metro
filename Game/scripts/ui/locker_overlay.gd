extends "res://scripts/ui/bag_overlay.gd"
## Both grids must share a SubViewport for Godot's native drag and drop.

const LOCKER_ART := "res://assets/textures/ui_locker/"
const LOCKER_LAYOUT := "res://content/locker_psd_layout.json"


func _build_panels(r: Control) -> void:
	var layout := Helper.load_json(LOCKER_LAYOUT)
	var window := Helper.rect_from(layout.window_bg)
	var bag_width := Helper.rect_from(Helper.load_json(BAG_LAYOUT).window_bg).size.x
	var gap := (r.size.x - window.size.x - bag_width) / 3.0
	var shift := Vector2(gap - window.position.x, 0)
	window.position += shift
	var badge := Helper.rect_from(layout.name_badge)
	badge.position += shift
	add_tex(r, "WindowBg", LOCKER_ART + "locker_window_bg.png", window)
	add_tex(r, "NameBadge", LOCKER_ART + "locker_name_badge.png", badge)
	add_lbl(r, "Title", "储物柜", badge, "Medium", 60, 100, Color("cccccc"), HORIZONTAL_ALIGNMENT_CENTER)

	var sort_rect := Helper.rect_from(layout.sort_btn)
	sort_rect.position += shift
	sort_rect.position.x = badge.end.x + 24
	sort_rect.size.x = 332
	var sort_bg := add_tex(r, "SortBg", LOCKER_ART + "sort_btn.png", sort_rect)
	var sort_label := add_lbl(r, "SortLabel", "C 一键整理", sort_rect, "Medium", 41, 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	Helper.make_invisible_btn(r, "SortBtn", sort_rect, _sort_locker, [sort_bg, sort_label])

	var start := Vector2(layout.grid_origin[0], layout.grid_origin[1]) + shift
	_add_grid(r, "locker", start, Vector2i(layout.cols, layout.rows), int(layout.cell_size), LOCKER_ART + "grid_cell.png")
	_add_bag(r, window.end.x + gap)


func _sort_locker() -> void:
	SoundEvents.result("item_sort", state.sort_container("locker").is_empty())
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C:
		_sort_locker()
		get_viewport().set_input_as_handled()
	else:
		super._unhandled_input(event)
