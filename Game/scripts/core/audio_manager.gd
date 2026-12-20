extends Node
## Shared event bank. Physical loops belong to their scene, UI survives pause.
const BANK = preload("res://scripts/core/sound_bank.gd").EVENTS
signal triggered(id: String)
var _streams := {}
var _pool := {}
var _last := {}
var _variants := {}
var _special_frame := -1
var _beds := {}
var _current := ""
var _rng := RandomNumberGenerator.new()
var _duck: Tween
var _enabled := DisplayServer.get_name() != "headless" or "--test-audio" in OS.get_cmdline_user_args()

func _ready() -> void:
	if not _enabled: return
	preload("res://scripts/core/sound_events.gd").manager = self
	for bus in ["UI", "SFX"]:
		_pool[bus] = []
		for i in (6 if bus == "UI" else 12):
			_pool[bus].append(_player(self, bus))
	for id in BANK:
		for path in BANK[id].files:
			if ResourceLoader.exists(path):
				_streams[path] = load(path)
			else:
				push_warning("Audio file missing: " + path)
	get_tree().node_added.connect(_bind)

func _player(parent: Node, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.process_mode = Node.PROCESS_MODE_ALWAYS if bus == "UI" else Node.PROCESS_MODE_PAUSABLE
	parent.add_child(p)
	return p

func _bind(node: Node) -> void:
	if node is BaseButton and not node.has_meta("metro_sound"):
		node.set_meta("metro_sound", true)
		node.mouse_entered.connect(_hover.bind(node))
		node.pressed.connect(_click, CONNECT_DEFERRED)

func _hover(btn: BaseButton) -> void:
	if not btn.disabled: play("ui_hover")

func _click() -> void:
	if _special_frame != Engine.get_process_frames(): play("ui_click")

func play(id: String, pan := 0.0) -> void:
	if not _enabled or not BANK.has(id): return
	var e: Dictionary = BANK[id]
	if not _pool.has(e.bus): return
	if id not in ["ui_hover","ui_click","dialogue_blip","countdown_tick","ui_slider_tick"]:
		_special_frame = Engine.get_process_frames()
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id,-10000)) < e.cooldown: return
	var paths: Array = e.files
	var index := 0
	if paths.size() > 1:
		index = (int(_variants.get(id,0)) + _rng.randi_range(1,paths.size()-1)) % paths.size()
		_variants[id] = index
	if not _streams.has(paths[index]): return
	_last[id] = now
	var pool: Array = _pool[e.bus]
	var voice: AudioStreamPlayer = pool[0]
	for candidate in pool:
		if not candidate.playing:
			voice = candidate
			break
	pool.erase(voice)
	pool.append(voice)
	voice.stream = _streams[paths[index]]
	voice.volume_db = e.db
	voice.pitch_scale = _rng.randf_range(.975,1.025) if paths.size()>1 else 1.0
	if id in ["enemy_alert","enemy_pounce"]:
		voice.bus = "Enemy"
		var panner := AudioServer.get_bus_effect(AudioServer.get_bus_index("Enemy"),0) as AudioEffectPanner
		if panner: panner.pan = clampf(pan,-.9,.9)
	else:
		voice.bus = e.bus
	voice.play()
	triggered.emit(id)
	if id == "player_hit":
		if _duck: _duck.kill()
		_duck = create_tween()
		_duck.tween_method(_duck_beds,0.0,-9.0,.045)
		_duck.tween_method(_duck_beds,-9.0,0.0,.45)

func _duck_beds(db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), db)

func local(owner_node: Node, id: String, active: bool) -> void:
	if not _enabled or not owner_node.is_inside_tree(): return
	var p := owner_node.get_node_or_null("Audio_" + id) as AudioStreamPlayer
	if not active:
		if p: p.stop()
		return
	if p and p.playing: return
	if not p:
		var path: String = BANK[id].files[0]
		if not _streams.has(path): return
		p = _player(owner_node,"SFX")
		p.name = "Audio_" + id
		p.volume_db = BANK[id].db
		p.stream = _streams[path].duplicate()
		if id == "cabin_step_loop":
			var steps := p.stream as AudioStreamWAV
			steps.loop_end = roundi(steps.get_length() * steps.mix_rate)
			steps.loop_mode = AudioStreamWAV.LOOP_FORWARD
	p.play()
	triggered.emit(id)

func zone(id: String) -> void:
	if not _enabled or id == _current: return
	_current = id
	if id != "" and not _beds.has(id):
		var path: String = BANK[id].files[0]
		if not _streams.has(path): return
		var bed := _player(self,"Ambience")
		bed.stream = _streams[path]
		(bed.stream as AudioStreamOggVorbis).loop = true
		bed.volume_db = -65
		_beds[id] = bed
	for key in _beds:
		var p: AudioStreamPlayer = _beds[key]
		if p.has_meta("fade"): p.get_meta("fade").kill()
		var fade := p.create_tween().set_trans(Tween.TRANS_SINE)
		p.set_meta("fade",fade)
		if key == id:
			if not p.playing: p.play()
			triggered.emit(id)
			fade.tween_property(p,"volume_db",float(BANK[key].db),.92).set_ease(Tween.EASE_OUT)
		else:
			fade.tween_property(p,"volume_db",-65.0,.88).set_ease(Tween.EASE_IN)
			fade.tween_callback(p.stop)

