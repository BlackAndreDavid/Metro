extends Control
## Instanced by Home with its existing state. Edit the .tscn for page layout.
var controller: Control
var pack_open := false
var time_fill:StyleBoxFlat
var time_tint:=Color.TRANSPARENT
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
	$BackpackButton.pressed.connect(toggle_pack)
	$LoadoutBar.configure(home)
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
	$Minimap.setup($StreetFrame/SurfaceBlock, home.font)
	for label in [$Timer, $InteractionPrompt, $Status]:
		label.add_theme_color_override("font_color", home.TEXT)
	$InteractionPrompt.add_theme_color_override("font_color", home.AMBER)
	$Status.add_theme_color_override("font_color", home.AMBER)
	for label in [$InteractionPrompt, $Status, $Timer, $StaminaLabel]:
		label.add_theme_color_override("font_outline_color", Color("252527"))
		label.add_theme_constant_override("outline_size", 5)

func confirm_station(station: String, message: String, picture: Texture2D) -> void:
	var dialog := preload("res://scenes/exploration/authored/station_confirmation.tscn").instantiate() as ConfirmationDialog
	add_child(dialog)
	var cost: int = controller.state.extraction_cost(station)
	dialog.title = "从 %s 撤离" % station
	dialog.get_node("Content/Description").text = message + ("\n车厢接应耗电 %d 度。" % cost if cost > 0 else "")
	dialog.get_node("Content/Illustration").texture = picture
	dialog.get_node("Content/Illustration").visible = picture != null
	controller.surface_block.interacting_npc = true
	dialog.confirmed.connect(func() -> void:
		controller.surface_block.interacting_npc = false
		dialog.queue_free()
		controller.extract_from_block(station))
	dialog.canceled.connect(func() -> void:
		controller.surface_block.interacting_npc = false
		dialog.queue_free())
	dialog.popup_centered()

func show_npc(id: String) -> void:
	if $StreetFrame/SurfaceBlock.interacting_npc: return
	var panel := preload("res://scripts/content/npc_interaction.gd").new()
	interaction_panels.add_child(panel)
	panel.setup(controller.state,$StreetFrame/SurfaceBlock,id)

func update_stamina(value: float, running: bool, slowed: float) -> void:
	$Stamina.value = value
	$StaminaLabel.text = "体力 %d / 100 · %s" % [int(value),"减速 %.1fs" % slowed if slowed > 0 else "跑步" if running else "松开Shift恢复" if $StreetFrame/SurfaceBlock.motion.exhausted else "Shift跑步"]

func on_player_attacked(seconds: float) -> void:
	controller.report("遭到扑击：探索时间减少%d秒，暂时减速。" % int(seconds))

func show_cabinet(id: String) -> void:
	if $StreetFrame/SurfaceBlock.inspecting_container: return
	var panel := preload("res://scripts/exploration/container_panel.gd").new()
	interaction_panels.add_child(panel)
	panel.setup(controller.state,$StreetFrame/SurfaceBlock,controller,id)

func toggle_pack() -> void:
	set_pack_open(not pack_open)

func set_pack_open(value: bool) -> void:
	if value and controller.state.backpack_item.is_empty():controller.report("未装备背包，仅可使用装备格。");return
	pack_open = value
	$PackAnchor.visible = value
	$StreetFrame/SurfaceBlock.inspecting_pack = value
	$BackpackButton.text = "关闭背包 [B]" if value else "背包 [B]"
	if not value:
		controller.clear_selection()
		controller.battery_slot_open = false

func refresh_active() -> void:
	$LoadoutBar.refresh()

func configure_legacy(home: Control) -> void:
	controller = home
	home.surface_location = null
	home.time_label = $Timer
	setup_clock()
	home.status = $Status
	$BackpackButton.pressed.connect(toggle_pack)
	$LoadoutBar.configure(home)
	$StreetFrame/SurfaceBlock.hide()
	$Minimap.hide()
	$InteractionPrompt.hide()
	$Stamina.hide()
	$StaminaLabel.hide()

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
	time_tint=Color("ed7169") if ratio<=.15 else Color("f0c96a") if ratio<=.5 else Color("82d9ad")
	time_fill.bg_color=time_tint;$Timer.add_theme_color_override("font_color",time_tint)
