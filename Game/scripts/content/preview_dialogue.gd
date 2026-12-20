extends SceneTree
## Plays an editor draft in the existing Godot dialogue view without advancing campaign state.

var director
var segment: Dictionary
var index := 0
var player: Node2D
var spot: Node2D

func _initialize() -> void:
	call_deferred("_open_preview")

func _open_preview() -> void:
	var draft: Variant
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--dialogue-preview="):
			draft = JSON.parse_string(FileAccess.get_file_as_string(argument.trim_prefix("--dialogue-preview=")))
	if not draft is Dictionary:
		push_error("缺少对白预览数据。")
		quit(1)
		return
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	root.title = "Metro · 主线对白预览"
	home.show_cabin()
	home.set_story_settings_hidden(true)
	home.view.process_mode = Node.PROCESS_MODE_DISABLED
	director = home.story
	director.set_process(false)
	var cabin = home.view.get_node_or_null("CabinArtwork")
	var player_layer: Node = cabin.get_node_or_null(director.PLAYER_LAYER) if cabin else null
	if player_layer:
		player = player_layer.get_node("Player")
		spot = player_layer.get_node("Momo")
	director.book = draft.definition
	director.ui.advance.disconnect(director.advance)
	director.ui.skip.disconnect(director.skip_portrait_lines)
	director.ui.advance.connect(_next)
	director.ui.skip.connect(_last)
	segment = director.book.nodes[draft.node]
	index = int(draft.line)
	_show_line()

func _show_line() -> void:
	director.present_line(segment, index)
	director.ui.auto_delay = 0.0
	director.ui.shield.show()
	var portrait: bool = director.ui.style == "portrait"
	if player != null:
		player.visible = not portrait
		spot.visible = not portrait
		if director.ui.style == "radio":
			director.ui.panel.follow(player.get_global_transform_with_canvas().origin / 3.0, false)

func _next() -> void:
	if index + 1 < segment.lines.size():
		index += 1
		_show_line()

func _last() -> void:
	index = segment.lines.size() - 1
	_show_line()
	director.ui.proceed()
