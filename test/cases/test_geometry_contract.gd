extends SceneTree
const State=preload("res://scripts/cabin_state.gd")
const Item=preload("res://scripts/items/item_definition.gd")
var failures:=0
var checks:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:call_deferred("run")
func run()->void:
	var state:=State.new()
	var item:Resource=Item.from_data({"id":"elbow","width":2,"height":2,"cells":[[0,0],[0,1],[1,1]],"texture_binding":{"x":-.25,"y":.5,"width":3,"height":1,"rotation":35}})
	state.ITEM_DEFINITIONS.elbow=item
	state.ITEM_DEFINITIONS.test_unit=Item.from_data({"id":"test_unit","width":1,"height":1})
	check(item.cell_offsets().size()==3 and Vector2i(1,0) not in item.cell_offsets(),"irregular item retains its empty cell")
	check(Vector2i(1,0) in item.cell_offsets(false,true) and Vector2i.ZERO not in item.cell_offsets(false,true),"mirror transforms the mask rather than just the sprite")
	check(Vector2i.ZERO in item.cell_offsets(true) and Vector2i(1,1) not in item.cell_offsets(true),"quarter turn transforms actual occupied cells")
	state.inventory.clear();var entry:Dictionary=state.make_entry("elbow",Vector2i.ZERO,false);state.inventory.append(entry)
	check(state.fits_item(state.inventory,state.SMALL,"test_unit",Vector2i(1,0)),"a second item fits into the hole")
	check(not state.fits_item(state.inventory,state.SMALL,"test_unit",Vector2i(0,1)),"solid occupied cells reject another item")
	check(state.entry_at("bag",Vector2i(1,0)).is_empty() and state.used_cells("bag")==3,"hit testing and capacity count actual occupied cells")
	state.inventory.append(state.make_entry("test_unit",Vector2i(1,0),false))
	check(not state.read_cargo(state.inventory,state.SMALL).is_empty(),"interlocking items survive cargo save validation")
	check(not state.fits_item(state.inventory,state.SMALL,"elbow",Vector2i.ZERO,false,true,entry.id),"mirroring is checked against occupied neighbours")
	check(item.texture_binding.rotation==35 and item.texture_binding.width==3,"manual texture binding remains independent of the physical mask")
	print("GEOMETRY_CONTRACT: %d checks, %d failures" % [checks,failures])
	if failures==0:print("GEOMETRY_CONTRACT_OK")
	quit(0 if failures==0 else 1)
