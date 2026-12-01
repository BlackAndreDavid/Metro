@tool
extends VBoxContainer

const Prop = preload("res://scripts/exploration/street_prop.gd")
const Street = preload("res://scripts/exploration/street_scene.gd")
const Rail = preload("res://scripts/cabin_map.gd")
var plugin: EditorPlugin
var editing: RefCounted
var panel: VBoxContainer
var selected: Prop
var heading: Label
var status: Label
var station: OptionButton
var controls := {}
var art: EditorResourcePicker
var syncing := false
var pair: LineEdit
var destination: OptionButton
var modes: CheckBox

func setup(owner_plugin: EditorPlugin, viewport_tools: RefCounted) -> void:
	plugin = owner_plugin
	editing = viewport_tools
	name = "Metro 对象微调"
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(scroll)
	panel = VBoxContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(panel)
	var handles := CheckBox.new()
	handles.text = "显示 2D 微调手柄"
	handles.button_pressed = true
	editing.enabled = true
	handles.toggled.connect(func(value: bool):
		editing.cancel()
		editing.enabled = value
		plugin.update_overlays())
	panel.add_child(handles)
	heading = Label.new()
	panel.add_child(heading)
	art = EditorResourcePicker.new()
	art.base_type = "Texture2D"
	art.resource_changed.connect(func(texture: Resource): change("texture", texture))
	panel.add_child(art)
	field("贴图偏移 X", "offset_x", -4000, 4000, true)
	field("贴图偏移 Y", "offset_y", -4000, 4000, true)
	field("碰撞宽度", "collision_width", 0, 1000)
	field("碰撞中心偏移", "collision_offset", -4000, 4000)
	field("交互半宽", "reach", 4, 400)
	field("门口偏移", "door_offset", -4000, 4000)
	field("到达 / 返回偏移", "landing_offset", -4000, 4000)
	modes = CheckBox.new()
	modes.text = "保留旧地图外观和交互"
	modes.toggled.connect(func(value: bool): change("preserve_legacy_style", value))
	panel.add_child(modes)
	pair = LineEdit.new()
	pair.placeholder_text = "出口配对编号"
	pair.text_submitted.connect(func(value: String): change("pair_id", value.strip_edges()))
	pair.focus_exited.connect(func(): change("pair_id", pair.text.strip_edges()))
	panel.add_child(pair)
	destination = OptionButton.new()
	destination.item_selected.connect(func(index: int): change("target_street_id", destination.get_item_metadata(index)))
	panel.add_child(destination)
	var hint := Label.new()
	hint.text = "黄：贴图　红：碰撞　蓝：入口　绿：落点\nShift 吸附，Esc 取消本次拖动。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(hint)
	for asset in [["building", "添加建筑"], ["barrier", "添加障碍"], ["passage", "添加切换点"]]:
		button(asset[1], add_asset.bind(asset[0]))
	station = OptionButton.new()
	for key in Rail.STATIONS:
		station.add_item(key)
	for index in station.item_count:
		if station.get_item_text(index) == "邮电新村":
			station.select(index)
			break
	panel.add_child(station)
	button("保存当前场景并隔离试玩", preview)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status)
	EditorInterface.get_selection().selection_changed.connect(selection_changed)
	selection_changed()

func button(title: String, callback: Callable) -> void:
	var item := Button.new()
	item.text = title
	item.pressed.connect(callback)
	panel.add_child(item)

func field(title: String, key: String, minimum: float, maximum: float, is_offset := false) -> void:
	var line := HBoxContainer.new()
	var caption := Label.new()
	caption.text = title
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(caption)
	var input := SpinBox.new()
	input.step = 1
	input.min_value = minimum
	input.max_value = maximum
	input.custom_minimum_size.x = 88
	input.value_changed.connect(func(value: float):
		if syncing or not is_instance_valid(selected):
			return
		if is_offset:
			var offset := selected.offset
			if key == "offset_x":
				offset.x = value
			else:
				offset.y = value
			change("offset", offset)
		else:
			change(key, value))
	line.add_child(input)
	panel.add_child(line)
	controls[key] = input

func selection_changed() -> void:
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	selected = nodes[0] as Prop if nodes.size() == 1 else null
	editing.select(selected)
	reload_destinations()
	refresh()

func reload_destinations() -> void:
	destination.clear()
	destination.add_item("选择目标街道")
	destination.set_item_metadata(0, "")
	if not is_instance_valid(selected) or selected.kind != 2:
		return
	var layout := load("res://scenes/exploration/street_layout.tscn") as PackedScene
	if layout == null:
		return
	var root := layout.instantiate()
	for street in root.get_children():
		if street is Street:
			destination.add_item("%s · %s" % [street.display_name, street.street_id])
			destination.set_item_metadata(destination.item_count - 1, street.street_id)
	root.free()

func refresh() -> void:
	syncing = true
	var valid := is_instance_valid(selected)
	heading.text = str(selected.name) if valid else "请选择一个 Metro 场景对象"
	art.editable = valid and not selected.preserve_legacy_style
	var texture: Texture2D = selected.texture if valid else null
	if art.edited_resource != texture:
		art.edited_resource = texture
	modes.visible = valid and (selected.preserve_legacy_style or selected.kind in [3, 4, 5])
	modes.set_pressed_no_signal(valid and selected.preserve_legacy_style)
	pair.visible = valid and selected.kind == 2
	destination.visible = pair.visible
	if pair.visible:
		if not pair.has_focus():
			pair.text = selected.pair_id
		for index in destination.item_count:
			if destination.get_item_metadata(index) == selected.target_street_id:
				destination.select(index)
				break
	for key in controls:
		var input: SpinBox = controls[key]
		var available := valid
		if available:
			match key:
				"collision_width", "collision_offset": available = selected.kind in [1, 3, 4]
				"reach": available = selected.kind in [2, 3, 4]
				"door_offset": available = selected.kind == 3
				"landing_offset": available = selected.kind in [2, 3]
		input.get_parent().visible = available
		input.editable = available and not selected.preserve_legacy_style
		if available and not input.get_line_edit().has_focus():
			var value: float = selected.offset.x if key == "offset_x" else selected.offset.y if key == "offset_y" else selected.get(key)
			input.set_value_no_signal(value)
	if valid and selected.preserve_legacy_style:
		heading.text += "（旧样式模式）"
	syncing = false

func _process(_delta: float) -> void:
	if is_visible_in_tree() and is_instance_valid(selected):
		refresh()

func change(key: String, value: Variant) -> void:
	if not syncing and is_instance_valid(selected):
		editing.commit(selected, "调整 Metro " + key, {key: selected.get(key)}, {key: value})

func add_asset(asset: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not root is Street:
		status.text = "请先打开独立街道子场景。"
		return
	var source := load("res://scenes/exploration/palette/%s.tscn" % asset) as PackedScene
	var instance := source.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Prop
	instance.position.x = clampf(320 + root.get_child_count() * 48, root.start_x + 24, root.start_x + root.length_px - 24)
	instance.element_id = "%s_%s_%s" % [root.street_id, asset, Time.get_ticks_usec()]
	var history := plugin.get_undo_redo()
	history.create_action("添加 Metro 场景对象", UndoRedo.MERGE_DISABLE, root)
	history.add_do_method(root, "add_child", instance, true)
	history.add_do_property(instance, "owner", root)
	history.add_do_reference(instance)
	history.add_undo_method(root, "remove_child", instance)
	history.commit_action()
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(instance)
	EditorInterface.edit_node(instance)
	status.text = "已放置，拖动节点决定街道位置。"

func preview() -> void:
	if EditorInterface.save_scene() != OK:
		status.text = "保存失败。请先将当前场景保存到工程。"
		return
	var project := ProjectSettings.globalize_path("res://")
	var args := PackedStringArray(["--path", project, "--script", "res://scripts/content/preview_level.gd",
		"--", "--preview-station=" + station.get_item_text(station.selected)])
	var pid := OS.create_process(OS.get_executable_path(), args)
	status.text = "已启动独立试玩。" if pid > 0 else "无法启动试玩进程。"
