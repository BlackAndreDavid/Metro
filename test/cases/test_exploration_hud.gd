extends SceneTree
const State = preload("res://scripts/cabin_state.gd")
const Content = preload("res://scripts/content/content_registry.gd")
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1;push_error(message)
func _initialize() -> void:call_deferred("run")
func key(code: Key) -> void:
	var e := InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=true;Input.parse_input_event(e)
	e = InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=false;Input.parse_input_event(e)
func run() -> void:
	root.size=Vector2i(1280,720)
	var home=load("res://scenes/game/home.tscn").instantiate();root.add_child(home)
	home.show_cabin();home.state.installed_charge=100
	home.loadout={"light":true,"heavy":false,"wide":false,"crowbar":false,"wrench":false};home.confirm_departure()
	await process_frame
	var street=home.surface_block;street.set_process(false)
	check(street.size==Vector2(1280,720) and not home.surface_pack.visible,"full screen world, backpack collapsed")
	check(not home.view.has_node("Location") and not home.view.has_node("Departure") and home.view.get_node("Stamina").position.y<160,"removed station/electric info; stamina below timer")
	check(home.view.get_node("Timer").z_index>home.view.get_node("StreetFrame").z_index and not home.time_label.text.is_empty(),"countdown remains above the full-screen world")
	var hud = home.view.get_node("PsdHudOverlay")
	var pause_rect: Rect2 = hud.vp_container.get_global_transform() * hud.root3840.get_node("PauseIcon").get_global_rect()
	var minimap_rect: Rect2 = home.view.get_node("Minimap").get_global_rect()
	check(not minimap_rect.intersects(pause_rect), "street minimap stays clear of the pause icon")
	check(not home.view.get_node("LoadoutBar").visible and hud.root3840.get_node("BagHint/Text").text=="背包【B】","only the PSD bag and equipment controls are shown")
	check(not home.view.has_node("BackpackButton") and not home.view.has_node("PackAnchor"), "no duplicate backpack controls")
	home.view.update_countdown(500,1000);check(home.view.time_tint==Color("f0c96a"),"countdown turns yellow at 50 percent")
	home.view.update_countdown(150,1000);check(home.view.time_tint==Color("ed7169"),"countdown turns red at 15 percent")
	home.view.update_countdown(900,1000);check(home.view.time_tint==Color("82d9ad"),"countdown remains green above half")
	check(street.shade.z_index > street.world_hero.z_index and street.shade.z_index < hud.z_index,"lighting covers the character, below the HUD")
	key(KEY_B);await process_frame
	check(home.view.pack_open and street.inspecting_pack and street.size==Vector2(1280,720),"B opens overlay without resizing world")
	var equipment = home.surface_pack.get_node("Equipment/WeaponsGrid")
	check(equipment.is_visible_in_tree() and equipment.container == "pocket","equipment shares the live pocket row")
	var pack_rect: Rect2 = home.surface_pack.get_global_rect()
	var grid_rect: Rect2 = home.surface_pack.get_node("BagGrid").get_global_rect()
	var badge: Control = home.surface_pack.get_node("HudBagBtn")
	check(not grid_rect.intersects(badge.get_global_rect()), "backpack title stays clear of the grid")
	check(pack_rect.encloses(grid_rect), "backpack storage remains inside its visible panel")
	var at: Vector2 = hud.vp_container.get_global_transform() * badge.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new();event.position=at;event.global_position=at;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down;Input.parse_input_event(event)
	await process_frame
	check(not home.view.pack_open and not street.inspecting_pack,"backpack mouse button closes overlay")
	# This healing fixture fits the new 2x2 active position; authored larger items are tested separately.
	home.state.ITEM_DEFINITIONS.meds.inventory_size=Vector2i(2,2);home.state.ITEM_DEFINITIONS.meds.occupancy.assign([Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)])
	home.state.inventory.clear();home.state.add_supply("meds","bag");home.state.health=50
	var id:int=home.state.inventory[0].id
	check(home.state.equip_active(id).is_empty() and home.state.inventory.is_empty(),"active item occupies no backpack grid")
	key(KEY_SPACE);await process_frame
	check(home.state.health==mini(100,50+int(home.state.ItemCatalog.definition("meds").get("active_use",{}).get("amount",25))) and home.state.active_item.is_empty(),"Space consumes equipped medical item")
	home.state.add_supply("tools","bag");home.state.equip_active(home.state.inventory[0].id)
	var count:int=home.state.inventory.size();var active_id:int=home.state.active_item.id
	check(not home.state.use_active().is_empty() and home.state.active_item.id==active_id,"nonusable item does not disappear")
	check(home.state.place({"source":"active","id":active_id,"rotated":true},"bag",Vector2i.ZERO) and home.state.active_item.is_empty() and home.state.inventory.size()==count+1,"active can rotate back into backpack without duplication")
	home.state.equip_active(home.state.inventory[0].id)
	var path:String=OS.get_environment("METRO_TEST_RESULTS").path_join("active-save.json")
	home.state.end_trip();home.state.save_current(path)
	var restored=State.new()
	check(restored.load_cabin(path,home.Rail.STATIONS.keys()) and restored.active_item.kind=="tools","v16 save restores independent active container")
	var old:Dictionary=home.state.save_data();old.version=15;old.erase("active_item");var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(old));f.close()
	check(restored.load_cabin(path,home.Rail.STATIONS.keys()) and restored.active_item.is_empty(),"v15 saves migrate with an empty active slot")
	var packed=State.new();packed.inventory.clear();packed.add_supply("tools","bag");packed.equip_active(packed.inventory[0].id)
	for y in range(4):
		for x in range(5):packed.inventory.append(packed.make_entry("bolts",Vector2i(x,y),false))
	var before:Dictionary=packed.save_data().duplicate(true)
	check(not packed.equip_active(packed.inventory[0].id).is_empty() and packed.save_data()==before,"full bag rejects swap atomically")
	check(not packed.unequip_active().is_empty() and packed.save_data()==before,"full bag rejects unequip without item loss")
	# Resume an isolated exploration for pickup and light rules.
	home.show_cabin();home.confirm_departure();await process_frame
	street=home.surface_block;street.set_process(false)
	var pickup=street.current_street.get_node("Middle/树下铜线")
	var slot:int=street.loot_slots[pickup]
	check(not home.state.ground_kind(slot).is_empty(),"outdoor loose spawn has loot")
	street.place_player(pickup.position.x)
	home.state.flashlight_on=true;street.update_interaction_visuals()
	check(not home.state.flashlight_on and street.can_take(slot),"outdoors auto switches off flashlight and permits pickup")
	check(street.interaction().get("piece")==pickup and pickup.visible,"the loose item uses its authored interaction")
	home.pick_up_surface_item(slot);street.update_interaction_visuals()
	check(home.state.ground_kind(slot).is_empty() and not pickup.visible,"loose pickup transfers once and hides sprite")
	var building=street.current_street.get_node("Middle/建筑1")
	street.place_player(building.area_bounds(street.current_street,"Interaction/Shape").get_center().x)
	street.interact()
	check(street.inside==building,"building doorway is usable")
	building.room_light=false
	var indoor=building.get_node("Interior/饮用水")
	street.place_player(street.current_street.to_local(indoor.global_position).x)
	street.refresh_scene()
	check(street.shade.visible and street.can_take(street.loot_slots[indoor]),"darkness does not block indoor pickup")
	building.room_light=true;home.state.flashlight_on=true
	check(street.auto_manage_flashlight() and not home.state.flashlight_on,"bright interior auto switches flashlight off")
	street.place_player(building.position.x);street.interact()
	check(street.inside==null and street.world_hero.z_index > building.z_index and street.world_hero.z_index < home.view.get_node("PsdHudOverlay").z_index,"return to the street with the player above the doorway and below the HUD")
	street.move_horizontal(1,.1,false)
	check(street.footstep_mode=="walk" and street.footstep_audio.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"walking selects seamless rustle loop")
	street.move_horizontal(1,.1,true);check(street.footstep_mode=="run","running selects separate impact loop")
	street.move_horizontal(0,.1,false);check(street.footstep_mode.is_empty() and not street.footstep_audio.playing,"footsteps stop immediately while idle")
	home.state.end_trip();home.show_cabin();home.state.station="同济大学";home.state.inventory.clear()
	home.confirm_departure();await process_frame
	var second_street = home.surface_block
	second_street.set_process(false)
	var entry = second_street.current_street.get_node("Middle/地铁站")
	check(entry.station_name=="同济大学" and is_equal_approx(second_street.player_x, entry.arrival(second_street.current_street).x) and not home.view.pack_open,"another station enters the same district through its own arrival")
	key(KEY_B);await process_frame
	check(home.view.pack_open and home.view.get_node("StreetFrame").size==Vector2(1280,720),"B overlay leaves shared scenery fullscreen")
	home.view.set_pack_open(false)
	second_street.place_player(second_street.current_street.get_node("Middle/前往四平路").position.x)
	second_street.interact()
	var exit_station = second_street.current_street.get_node("Middle/地铁站")
	second_street.place_player(exit_station.position.x)
	home.state.car_power = home.state.CAR_CAPACITY
	second_street.interact()
	home.view.get_node("ConfirmExtractOverlay/ViewportContainer/Viewport/Root3840/Modal/OkBtn").pressed.emit()
	await process_frame
	check(home.screen == "cabin" and home.state.station == "四平路" and not home.state.trip_active,"using another portal returns to the cabin at that station")
	home.queue_free();await process_frame
	print("EXPLORATION_HUD: %d checks, %d failures"%[checks,failures]);if failures==0:print("EXPLORATION_HUD_OK")
	quit(1 if failures else 0)

func battery_center(control:Control)->Vector2:return control.get_global_rect().get_center()
