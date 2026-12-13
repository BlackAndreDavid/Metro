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
	check(street.size==Vector2(1280,720) and not home.view.get_node("PackAnchor").visible,"full screen world, backpack collapsed")
	check(not home.view.has_node("Location") and not home.view.has_node("Departure") and home.view.get_node("Stamina").position.y<160,"removed station/electric info; stamina below timer")
	check(home.view.get_node("Timer").z_index>home.view.get_node("StreetFrame").z_index and not home.time_label.text.is_empty(),"countdown remains above the full-screen world")
	check(home.view.get_node("LoadoutBar").position.x>800 and home.view.get_node("LoadoutBar").position.y>500,"equipment and active slots are at bottom right")
	check(home.view.get_node("BackpackButton").position.x<50 and battery_center(home.view.get_node("BackpackButton")).y>600,"backpack button is at bottom left")
	var settings_rect: Rect2 = home.get_node("SettingsButton").get_global_rect()
	var minimap_rect: Rect2 = home.view.get_node("Minimap").get_global_rect()
	check(minimap_rect.position.y > settings_rect.end.y, "street minimap sits below the settings button")
	home.view.update_countdown(500,1000);check(home.view.time_tint==Color("f0c96a"),"countdown turns yellow at 50 percent")
	home.view.update_countdown(150,1000);check(home.view.time_tint==Color("ed7169"),"countdown turns red at 15 percent")
	home.view.update_countdown(900,1000);check(home.view.time_tint==Color("82d9ad"),"countdown remains green above half")
	check(street.shade.z_index>street.world_hero.z_index,"one lighting overlay covers actors, interactables and their outline")
	key(KEY_B);await process_frame
	check(home.view.pack_open and street.inspecting_pack and street.size==Vector2(1280,720),"B opens overlay without resizing world")
	var pack_rect: Rect2 = home.view.get_node("PackAnchor").get_global_rect()
	check(not pack_rect.intersects(home.view.get_node("LoadoutBar").get_global_rect()), "open backpack leaves the equipment slots clear")
	check(not pack_rect.intersects(home.view.get_node("BackpackButton").get_global_rect()), "open backpack leaves its close button clear")
	var b=home.view.get_node("BackpackButton");var at:Vector2=b.get_global_rect().get_center()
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
	var old:Dictionary=home.state.save_data();old.version=15;old.furniture_layout.erase("preparation");old.furniture_layout.erase("window");old.erase("active_item");var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(old));f.close()
	check(restored.load_cabin(path,home.Rail.STATIONS.keys()) and restored.active_item.is_empty(),"v15 saves migrate with an empty active slot")
	var packed=State.new();packed.inventory.clear();packed.add_supply("tools","bag");packed.equip_active(packed.inventory[0].id)
	for y in range(4):
		for x in range(5):packed.inventory.append(packed.make_entry("bolts",Vector2i(x,y),false))
	var before:Dictionary=packed.save_data().duplicate(true)
	check(not packed.equip_active(packed.inventory[0].id).is_empty() and packed.save_data()==before,"full bag rejects swap atomically")
	check(not packed.unequip_active().is_empty() and packed.save_data()==before,"full bag rejects unequip without item loss")
	# Resume an isolated exploration for pickup and light rules.
	home.confirm_departure();await process_frame;street=home.surface_block;street.set_process(false)
	var drop = street.current_street.get_node("Middle/路边饮用水")
	var slot:int = street.loot_slots[drop][0]
	street.player_x=street.interaction_bounds(drop,slot).get_center().x
	home.state.flashlight_on=true
	street.update_interaction_visuals()
	check(not home.state.flashlight_on and street.can_take(slot),"outdoor light switches off the flashlight and permits pickup")
	home.pick_up_surface_item(slot)
	street.update_interaction_visuals()
	check(home.state.ground_kind(slot).is_empty() and not drop.visible,"loose pickup transfers once and hides sprite")
	street.player_x=1280
	street.move_horizontal(1,.1,false)
	check(street.footstep_mode=="walk" and street.footstep_audio.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"walking selects seamless rustle loop")
	street.move_horizontal(1,.1,true);check(street.footstep_mode=="run","running selects separate impact loop")
	street.move_horizontal(0,.1,false);check(street.footstep_mode.is_empty() and not street.footstep_audio.playing,"footsteps stop immediately while idle")
	home.state.end_trip();home.show_cabin();home.state.station="四平路";home.state.inventory.clear()
	home.confirm_departure();await process_frame
	var second_street = home.surface_block
	second_street.set_process(false)
	var entry = second_street.station_nodes["四平路"]
	check(second_street != street and is_equal_approx(second_street.player_x,entry.arrival(second_street.current_street).x) and not home.view.pack_open,"another station enters the same map through its own portal")
	key(KEY_B);await process_frame
	check(home.view.pack_open and home.view.get_node("StreetFrame").size==Vector2(1280,720),"B overlay leaves shared scenery fullscreen")
	home.view.set_pack_open(false)
	var exit_station = second_street.station_nodes["邮电新村"]
	var postal = second_street.rooms["street_postal"]
	second_street.change_street(postal,exit_station.arrival(postal))
	second_street.player_x=exit_station.area_bounds(postal,"Interaction/Shape").get_center().x
	home.state.car_power = home.state.CAR_CAPACITY
	second_street.interact()
	home.view.find_child("StationConfirmation",true,false).confirmed.emit()
	check(home.screen == "cabin" and home.state.station == "邮电新村" and not home.state.trip_active,"using another portal returns to the cabin at that station")
	home.queue_free();await process_frame
	print("EXPLORATION_HUD: %d checks, %d failures"%[checks,failures]);if failures==0:print("EXPLORATION_HUD_OK")
	quit(1 if failures else 0)

func battery_center(control:Control)->Vector2:return control.get_global_rect().get_center()
