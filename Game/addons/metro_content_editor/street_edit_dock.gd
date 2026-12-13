@tool
extends VBoxContainer

const DISTRICT_PATH := "res://scenes/exploration/authored/street_district.tres"
const Piece = preload("res://scripts/exploration/street_piece.gd")
const Street = preload("res://scripts/exploration/street_map.gd")
const PieceTargets := {
	"贴图": ["Art", "Exterior/外立面", "Interior/内侧"],
	"剖面贴图": ["Interior/内侧"],
	"实体碰撞": ["Body/Shape"],
	"怪物命中区": ["Hitbox/Shape"],
	"交互范围": ["Interaction/Shape"],
	"到达落点": ["Arrival", "Spawn", "."],
	"物资掉落路径": ["DropPath"],
	"室外落点": ["Outside"],
}
var stations: OptionButton
var selection_label: Label
var status: Label
var targets: Dictionary = {}
var piece: Node2D

func setup() -> void:
	name = "Metro 街道编辑"
	stations = OptionButton.new()
	add_child(stations)
	button("打开所选站点街景", open_street)
	button("刷新已登记站点", reload_stations)
	button("校验街道、站口和物件", validate_streets)
	button("保存当前场景并隔离试玩", play_street)
	selection_label = Label.new()
	selection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(selection_label)
	for caption in PieceTargets:
		targets[caption] = button("定位：" + caption, focus_target.bind(caption))
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	reload_stations()
	EditorInterface.get_selection().selection_changed.connect(update_selection)
	update_selection()

func button(caption: String, callback: Callable) -> Button:
	var control := Button.new()
	control.text = caption
	control.pressed.connect(callback)
	add_child(control)
	return control

func reload_stations() -> void:
	var prior := station_name()
	stations.clear()
	var district = ResourceLoader.load(DISTRICT_PATH, "Resource", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var scenes: Dictionary = district.station_scenes()
	for name in scenes:
		stations.add_item(name)
		var scene: PackedScene = scenes[name]
		stations.set_item_metadata(stations.item_count - 1, scene.resource_path)
		if name == prior:
			stations.select(stations.item_count - 1)

func station_name() -> String:
	return stations.get_item_text(stations.selected) if stations.selected >= 0 else ""

func open_street() -> void:
	if stations.selected >= 0:
		EditorInterface.open_scene_from_path(stations.get_item_metadata(stations.selected))
		EditorInterface.set_main_screen_editor("2D")

func validate_streets() -> void:
	var district = ResourceLoader.load(DISTRICT_PATH, "Resource", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var issues: PackedStringArray = district.issues()
	status.text = "已校验 %d 条街道、%d 个出站站口。" % [district.streets.size(), district.station_scenes().size()] if issues.is_empty() else "\n".join(issues)

func play_street() -> void:
	var station := station_name()
	if station.is_empty() or EditorInterface.save_scene() != OK:
		status.text = "请选择站点，并打开可保存的工程场景。"
		return
	var args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://scripts/content/preview_level.gd", "--", "--preview-station=" + station])
	var pid := OS.create_process(OS.get_executable_path(), args)
	status.text = "正在隔离试玩：" + station if pid > 0 else "无法启动试玩。"

func update_selection() -> void:
	piece = null
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	if nodes.size() == 1:
		var current: Node = nodes[0]
		while current != null:
			if current is Piece or current is Street:
				piece = current
				break
			current = current.get_parent()
	selection_label.text = "当前对象：" + str(piece.name) if is_instance_valid(piece) else "在场景树中选中一个街道部件。"
	for caption in targets:
		targets[caption].disabled = find_target(caption) == null

func find_target(caption: String) -> Node2D:
	if not is_instance_valid(piece):
		return null
	for path in PieceTargets[caption]:
		if path == "." and (not piece is Piece or piece.kind != Piece.Kind.ENEMY):
			continue
		var target := piece.get_node_or_null(path) as Node2D
		if target != null:
			return target
	return null

func focus_target(caption: String) -> void:
	var target := find_target(caption)
	if target == null:
		return
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(target)
	EditorInterface.edit_node(target)
	EditorInterface.set_main_screen_editor("2D")
