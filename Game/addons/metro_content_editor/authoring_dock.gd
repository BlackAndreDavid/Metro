@tool
extends VBoxContainer

const Presets = preload("res://scripts/ui/animation_presets.gd")
const Rule = preload("res://scripts/ui/interaction_rule.gd")
const Router = preload("res://scripts/ui/panel_router.gd")
var plugin: EditorPlugin
var info: Label
var presets: OptionButton
var clip_name: LineEdit
var duration: SpinBox
var dx: SpinBox
var dy: SpinBox
var factor: SpinBox
var selected_clip: LineEdit
var replace_preset: CheckBox

func setup(owner_plugin: EditorPlugin) -> void:
	plugin = owner_plugin
	name = "Metro 场景与 UI"
	button("打开车厢取景场景", func(): EditorInterface.open_scene_from_path("res://scenes/game/home_backdrop.tscn"))
	button("打开 UI 交互示例", func(): EditorInterface.open_scene_from_path("res://scenes/ui/authoring_demo.tscn"))
	button("添加交互规则到选中控件", add_rule)
	button("检查当前 UI 场景命名", lint_ui)
	presets = OptionButton.new()
	add_child(presets)
	refresh_presets()
	clip_name = LineEdit.new()
	clip_name.placeholder_text = "动画或预设名，如 settings_slide_in"
	add_child(clip_name)
	duration = number("时长 / 秒", 0.05, 20, 0.25, 0.05)
	dx = number("偏移 X", -4000, 4000, 160, 1)
	dy = number("偏移 Y", -4000, 4000, 0, 1)
	factor = number("缩放倍率", 0.1, 4, 1.08, 0.01)
	button("套用到选中控件的 AnimationPlayer", apply_preset)
	selected_clip = LineEdit.new()
	selected_clip.placeholder_text = "要保存的现有动画名"
	add_child(selected_clip)
	replace_preset = CheckBox.new()
	replace_preset.text = "允许覆盖同名预设"
	add_child(replace_preset)
	button("将现有动画保存为预设", save_preset)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info)

func button(title: String, callback: Callable) -> void:
	var control := Button.new()
	control.text = title
	control.pressed.connect(callback)
	add_child(control)

func number(title: String, low: float, high: float, value: float, step: float) -> SpinBox:
	var line := HBoxContainer.new()
	add_child(line)
	var caption := Label.new()
	caption.text = title
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(caption)
	var input := SpinBox.new()
	input.min_value = low
	input.max_value = high
	input.step = step
	input.value = value
	line.add_child(input)
	return input


func refresh_presets() -> void:
	presets.clear()
	for title in ["淡入", "淡出", "滑入", "滑出", "缩放到倍率", "恢复缩放"]:
		presets.add_item(title)
	var directory := DirAccess.open(Presets.DIRECTORY)
	if directory == null:
		return
	for file in directory.get_files():
		if file.ends_with(".tres"):
			presets.add_item(file.get_basename())
			presets.set_item_metadata(presets.item_count - 1, Presets.DIRECTORY.path_join(file))

func selection() -> Control:
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	return nodes[0] as Control if nodes.size() == 1 else null

func add_rule() -> void:
	var component := selection()
	var root := EditorInterface.get_edited_scene_root()
	if component == null or root == null:
		info.text = "请在场景树中选中一个 Control 或按钮。"
		return
	var router := root.get_node_or_null("MetroPanelRouter")
	var undo := plugin.get_undo_redo()
	undo.create_action("添加 Metro UI 交互规则", UndoRedo.MERGE_DISABLE, root)
	if router == null:
		router = Router.new()
		router.name = "MetroPanelRouter"
		add_owned(undo, root, router, root)
	var rule := Rule.new()
	rule.name = "MetroInteraction"
	rule.component = component
	rule.source_panel = component.get_parent() as Control
	rule.router = router
	add_owned(undo, component, rule, root)
	undo.commit_action()
	EditorInterface.edit_node(rule)
	info.text = "在 Inspector 中选择触发、动作、目标、动画和顺序。"

func valid_name(value: String) -> bool:
	var pattern := RegEx.create_from_string("^[a-z][a-z0-9_]{0,47}$")
	return pattern.search(value) != null

func lint_ui() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not root is Control:
		info.text = "请打开以 Control 为根节点的 UI 场景。"
		return
	var errors := PackedStringArray()
	if not valid_name(root.name):
		errors.append("页面根节点建议用 snake_case：" + str(root.name))
	for node in root.find_children("*", "Control", true, false):
		if not valid_name(node.name):
			errors.append("节点建议用 snake_case：" + str(root.get_path_to(node)))
	info.text = "UI 场景命名通过。" if errors.is_empty() else "\n".join(errors)

func add_owned(undo: EditorUndoRedoManager, parent: Node, child: Node, root: Node) -> void:
	undo.add_do_method(parent, "add_child", child, true)
	undo.add_do_property(child, "owner", root)
	undo.add_do_reference(child)
	undo.add_undo_method(parent, "remove_child", child)

func apply_preset() -> void:
	var control := selection()
	var root := EditorInterface.get_edited_scene_root()
	var id := clip_name.text.strip_edges()
	if control == null or root == null or not valid_name(id):
		info.text = "请选择一个控件并填写小写字母、数字、下划线组成的动画名。"
		return
	var index := presets.selected
	var clip: Animation
	if index < 6:
		clip = Presets.make(index, duration.value, Vector2(dx.value, dy.value), factor.value)
	else:
		clip = load(str(presets.get_item_metadata(index))) as Animation
	if clip == null:
		info.text = "无法读取该预设。"
		return
	var animator := control.get_node_or_null("MetroAnimations") as AnimationPlayer
	var library := AnimationLibrary.new()
	if animator != null and animator.has_animation_library(""):
		library = animator.get_animation_library("")
	if library.has_animation(id):
		info.text = "同名动画已存在，请换名后再套用。"
		return
	var undo := plugin.get_undo_redo()
	undo.create_action("套用 Metro UI 动画", UndoRedo.MERGE_DISABLE, root)
	if animator == null:
		animator = AnimationPlayer.new()
		animator.name = "MetroAnimations"
		add_owned(undo, control, animator, root)
	if not animator.has_animation_library(""):
		undo.add_do_method(animator, "add_animation_library", "", library)
		undo.add_undo_method(animator, "remove_animation_library", "")
	undo.add_do_method(library, "add_animation", id, Presets.bind(clip, control))
	undo.add_undo_method(library, "remove_animation", id)
	undo.commit_action()
	EditorInterface.edit_node(animator)
	info.text = "到动画面板预览和编辑关键帧，或在交互规则里引用 " + id

func save_preset() -> void:
	var control := selection()
	var id := clip_name.text.strip_edges()
	var animator := control.get_node_or_null("MetroAnimations") as AnimationPlayer if control != null else null
	var clip_id := selected_clip.text.strip_edges()
	if animator == null or not animator.has_animation(clip_id) or not valid_name(id):
		info.text = "请选择动画所属控件，填写现有动画名和合法预设名。"
		return
	var clip := animator.get_animation(clip_id)
	for index in clip.get_track_count():
		if clip.track_get_type(index) != Animation.TYPE_VALUE or str(clip.track_get_path(index)) not in [".:position", ".:scale", ".:modulate:a", ".:modulate"]:
			info.text = "共享预设只接受控件自身的位置、缩放和颜色/透明度轨道。"
			return
	if is_zero_approx(control.scale.x) or is_zero_approx(control.scale.y):
		info.text = "控件缩放为零，无法转换成相对预设。"
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Presets.DIRECTORY))
	var path := Presets.DIRECTORY.path_join(id + ".tres")
	if FileAccess.file_exists(path) and not replace_preset.button_pressed:
		info.text = "已存在同名预设。可以另存新名，或勾选允许覆盖后保存。"
		return
	var error := ResourceSaver.save(Presets.normalize(clip, control), path)
	if error == OK:
		replace_preset.button_pressed = false
		refresh_presets()
		EditorInterface.get_resource_filesystem().scan()
	info.text = "已保存预设副本。" if error == OK else error_string(error)
