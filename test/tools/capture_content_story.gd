extends SceneTree
var output := OS.get_environment("METRO_TEST_RESULTS")
func _initialize() -> void: call_deferred("run")
func capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name+".png"))
func run() -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Requires a rendered display and METRO_TEST_RESULTS")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview", true)
	root.add_child(home)
	if home.screen == "rules": home.dismiss_rules()
	var story = home.story
	story.start()
	await create_timer(0.5).timeout
	story.ui._finish_text()
	story.ui.auto_delay = 0
	await capture("story-opening")
	# Capture the separate post-move-in state without changing a player slot.
	story.cancel()
	home.state.mark_story("independent")
	home.state.mark_story("resident")
	story.player.position.x = story.spot.position.x - 220
	await process_frame
	await capture("story-nearby")
	if not story.talk():
		push_error("Unable to start cabin conversation")
		quit(1)
		return
	story.ui._finish_text()
	await capture("story-portrait")
	home.queue_free()
	await process_frame
	print("CONTENT_STORY_CAPTURE_OK")
	quit()
