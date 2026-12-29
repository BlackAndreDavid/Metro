extends Node
## Global cache for parsed JSON layouts, preloaded UI PackedScenes, and textures.
## Eliminates repeated synchronous disk reads & JSON parsing during screen transitions.

const PRELOAD_SCENES := [
	"res://scenes/ui/pasocol_desktop.tscn",
	"res://scenes/commerce/trade.tscn",
	"res://scenes/ui/skills_page.tscn",
	"res://scenes/map/metro_map.tscn",
]
const PRELOAD_TEXTURES := [
	"res://assets/textures/ui_pasocol/pasocol_minimap_base.png",
	"res://assets/textures/ui_pasocol/pasocol_minimap_names.png",
]

var _json_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _scene_cache: Dictionary = {}
var _requested: Array[String] = []
var _warm_started := false


func _ready() -> void:
	# Godot reads the project theme before importing fonts on a clean checkout.
	# Bind them on the shared theme once the game starts, before the first scene.
	var project_theme: Theme = load("res://assets/ui/metro_theme.tres")
	project_theme.default_font = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
	project_theme.set_font("font", "Button", preload("res://assets/fonts/HarmonyOS_Sans_SC_Bold.ttf"))
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() != "headless":
		call_deferred("start_background_preload")


func start_background_preload() -> void:
	if _warm_started:
		return
	_warm_started = true
	for p in PRELOAD_TEXTURES:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)
			_requested.append(p)
	for p in PRELOAD_SCENES:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)
			_requested.append(p)


func _process(_delta: float) -> void:
	if _requested.is_empty():
		return
	var done: Array[String] = []
	for p in _requested:
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(p)
			if res is PackedScene:
				_scene_cache[p] = res
			elif res is Texture2D:
				_tex_cache[p] = res
			done.append(p)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			done.append(p)
	for p in done:
		_requested.erase(p)


func get_json(path: String) -> Dictionary:
	if _json_cache.has(path):
		return _json_cache[path]
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var out: Dictionary = parsed if parsed is Dictionary else {}
	_json_cache[path] = out
	return out


func get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if path in _requested:
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(path) as Texture2D
			_requested.erase(path)
			if res != null:
				_tex_cache[path] = res
				return res
	var tex := load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


func get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	if path in _requested:
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(path) as PackedScene
			_requested.erase(path)
			if res != null:
				_scene_cache[path] = res
				return res
	var scn := load(path) as PackedScene
	if scn != null:
		_scene_cache[path] = scn
	return scn


func is_ready(path: String) -> bool:
	if _scene_cache.has(path) or _tex_cache.has(path):
		return true
	return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED
