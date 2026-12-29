extends Control

const SoundEvents = preload("res://scripts/core/sound_events.gd")
## Instanced by Home with its existing state. Edit the .tscn for page layout.
const HudOverlayScript = preload("res://scripts/ui/exploration_hud_overlay.gd")
const ConfirmOverlayScript = preload("res://scripts/ui/confirm_extract_overlay.gd")

var controller: Control
var pack_open := false
var _exhausted := false
var _tick := -1
var time_fill:StyleBoxFlat
var time_tint:=Color.TRANSPARENT
var _hud_overlay: Control
@onready var interaction_panels: Control = $InteractionLayer/Panels

func configure(home: Control) -> void:
	controller = home
	interaction_panels.theme = home.theme
	home.surface_location = null
	home.time_label = $Timer
	setup_clock()
	home.surface_prompt = $InteractionPrompt
	home.status = $Status
	home.surface_block = $StreetFrame/SurfaceBlock
	$LoadoutBar.configure(home)
	$CellName/HideTimer.timeout.connect($CellName.hide)
	$StreetFrame/SurfaceBlock.map_cell_entered.connect(show_cell_name)
	if home.story:
		$StreetFrame/SurfaceBlock.story_available = home.story.can_play_surface_event
		$StreetFrame/SurfaceBlock.zone_requested.connect(home.story.notify_zone)
		home.state.surface_pickup.connect($StreetFrame/SurfaceBlock.on_surface_pickup)
	$StreetFrame/SurfaceBlock.setup(home.state, home.font)
	$StreetFrame/SurfaceBlock.pickup_requested.connect(home.pick_up_surface_item)
	$StreetFrame/SurfaceBlock.extraction_requested.connect(home.extract_from_block)
	if home.surface_block.has_signal("station_confirmation_requested"):
		home.surface_block.connect("station_confirmation_requested", confirm_station)
	$StreetFrame/SurfaceBlock.vehicle_requested.connect(home.show_vehicle)
	$StreetFrame/SurfaceBlock.npc_requested.connect(show_npc)
	$StreetFrame/SurfaceBlock.cabinet_requested.connect(show_cabinet)
	$StreetFrame/SurfaceBlock.lighting_changed.connect(home.refresh_surface_light)
	$StreetFrame/SurfaceBlock.motion_updated.connect(update_stamina)
	$StreetFrame/SurfaceBlock.player_attacked.connect(on_player_attacked)
	$StreetFrame/SurfaceBlock.moved.connect(home.update_surface_position)
	$Minimap.setup($StreetFrame/SurfaceBlock)
	$Minimap.z_index = 22
	_setup_psd_hud(home)
	for label in [$Timer, $InteractionPrompt, $Status]:
		label.add_theme_color_override("font_color", home.TEXT)
	$InteractionPrompt.add_theme_color_override("font_color", home.AMBER)
	$Status.add_theme_color_override("font_color", home.AMBER)
	for label in [$InteractionPrompt, $Status, $Timer, $StaminaLabel]:
		label.add_theme_color_override("font_outline_color", Color("252527"))
		label.add_theme_constant_override("outline_size", 5)

func show_cell_name(display_name: String) -> void:
	$CellName.text = display_name
	$CellName.show()
	$CellName/HideTimer.start()

func _setup_psd_hud(home: Control) -> void:
	_hud_overlay = HudOverlayScript.new()
	_hud_overlay.name = "PsdHudOverlay"
	_hud_overlay.z_index = 18
	_hud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_hud_overlay)
	_hud_overlay.configure(home, toggle_pack, func(): home.show_settings())
	# Hide legacy overlapping chrome & bottom-right LoadoutBar visually while preserving nodes for compatibility
	for n in [$Timer, $TimeBattery, $BatteryCap, $StaminaLabel, $Stamina, $LoadoutBar]:
		n.visible = false
	$InteractionPrompt.offset_left = 310.0
	$InteractionPrompt.offset_top = 630.0
	$InteractionPrompt.offset_right = 1240.0
	$InteractionPrompt.offset_bottom = 662.0
	$Status.offset_left = 310.0
	$Status.offset_top = 664.0
	$Status.offset_right = 1240.0
	$Status.offset_bottom = 694.0
	_align_minimap_to_psd()
	resized.connect(_align_minimap_to_psd)

func _align_minimap_to_psd() -> void:
	var sx := size.x / 3840.0 if size.x > 0 else 1280.0 / 3840.0
	var sy := size.y / 2160.0 if size.y > 0 else 720.0 / 2160.0
	$Minimap.anchor_left = 0.0
	$Minimap.anchor_right = 0.0
	$Minimap.offset_left = 3167.0 * sx
	$Minimap.offset_top = 127.0 * sy
	$Minimap.offset_right = (3167.0 + 485.0) * sx
	$Minimap.offset_bottom = (127.0 + 493.0) * sy

func _process(_delta: float) -> void:
	if _hud_overlay != null and $Timer.text.begins_with("地库"):
		_hud_overlay.update_time_caption($Timer.text)

func confirm_station(station: String, message: String, _picture: Texture2D) -> void:
	var cost: int = controller.state.extraction_cost(station)
	var body := message + ("\n车厢接应耗电 %d 度。" % cost if cost > 0 else "")
	var overlay := ConfirmOverlayScript.new()
	overlay.name = "ConfirmExtractOverlay"
	overlay.close_on_escape = true
	overlay.z_index = 40
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	overlay.configure(station, body)
	controller.surface_block.interacting_npc = true
	# Extraction removes this page and its SubViewport. Finish the click first.
	overlay.confirmed.connect(_confirm_extraction.bind(overlay, station), CONNECT_DEFERRED)
	overlay.canceled.connect(func() -> void:
		controller.surface_block.interacting_npc = false
		overlay.queue_free())

func _confirm_extraction(overlay: Control, station: String) -> void:
	if not is_inside_tree() or overlay.is_queued_for_deletion():
		return
	controller.surface_block.interacting_npc = false
	overlay.queue_free()
	controller.extract_from_block(station)

func show_npc(id: String) -> void:
	controller.story.start_character_encounter(id)

func update_stamina(value: float, running: bool, slowed: float) -> void:
	$Stamina.value = value
	var tired: bool = $StreetFrame/SurfaceBlock.motion.exhausted
	if tired and not _exhausted: SoundEvents.play("stamina_exhaust")
	_exhausted = tired
	$StaminaLabel.text = "体力 %d / 100 · %s" % [int(value),"减速 %.1fs" % slowed if slowed > 0 else "跑步" if running else "松开Shift恢复" if $StreetFrame/SurfaceBlock.motion.exhausted else "Shift跑步"]
	if _hud_overlay != null:
		_hud_overlay.update_stamina(value, running, slowed, $StreetFrame/SurfaceBlock.motion.exhausted)

func on_player_attacked(seconds: float) -> void:
	controller.report("遭到扑击：探索时间减少%d秒，暂时减速。" % int(seconds))
	SoundEvents.play("player_hit")

func show_cabinet(id: String) -> void:
	if $StreetFrame/SurfaceBlock.inspecting_container: return
	SoundEvents.play("cabinet_open")
	var panel := preload("res://scripts/exploration/container_panel.gd").new()
	interaction_panels.add_child(panel)
	panel.setup(controller.state,$StreetFrame/SurfaceBlock,controller,id)

func toggle_pack() -> void:
	set_pack_open(not pack_open)

func set_pack_open(value: bool) -> void:
	if value and controller.state.backpack_item.is_empty():controller.report("未装备背包，仅可使用装备格。");return
	if pack_open != value: SoundEvents.play("bag_open" if value else "bag_close")
	pack_open = value
	$StreetFrame/SurfaceBlock.inspecting_pack = value
	controller.surface_pack.visible = value
	if value:
		refresh_bag()
	else:
		controller.clear_selection()
		controller.close_battery_slot()
	# Interactions change even if no movement occurs after dropping an item.
	controller.update_surface_position()

func refresh_bag() -> void:
	if pack_open:
		_hud_overlay.refresh_bag()

func refresh_active() -> void:
	$LoadoutBar.refresh()

func setup_clock() -> void:
	if time_fill!=null:return
	var background:=StyleBoxFlat.new();background.bg_color=Color("b8b8b8");background.border_color=Color("777777");background.set_border_width_all(2);background.set_corner_radius_all(3)
	time_fill=StyleBoxFlat.new();time_fill.bg_color=Color("82d9ad");time_fill.set_corner_radius_all(2)
	$TimeBattery.add_theme_stylebox_override("background",background);$TimeBattery.add_theme_stylebox_override("fill",time_fill)
	var stamina_bg := StyleBoxFlat.new(); stamina_bg.bg_color = Color("35353b"); stamina_bg.border_color = Color("aaa9a8"); stamina_bg.set_border_width_all(1)
	var stamina_fill := StyleBoxFlat.new(); stamina_fill.bg_color = Color("a279d2")
	$Stamina.add_theme_stylebox_override("background", stamina_bg); $Stamina.add_theme_stylebox_override("fill", stamina_fill)

func update_countdown(remaining:int,total:int) -> void:
	setup_clock()
	$TimeBattery.max_value=maxi(1,total);$TimeBattery.value=remaining
	var ratio:=float(remaining)/maxi(1,total)
	var seconds := ceili(remaining / 1000.0)
	if ratio <= .15 and seconds > 0 and seconds != _tick and controller != null and controller.state.sheltered_ms < 0:
		SoundEvents.play("countdown_tick")
		_tick = seconds
	time_tint=Color("ed7169") if ratio<=.15 else Color("f0c96a") if ratio<=.5 else Color("82d9ad")
	time_fill.bg_color=time_tint;$Timer.add_theme_color_override("font_color",time_tint)
	if _hud_overlay != null:
		_hud_overlay.update_countdown(remaining, total)
