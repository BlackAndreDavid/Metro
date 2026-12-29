class_name MetroItem
extends Resource
## Storable objects have inventory orientation independent of furniture pose.
@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var inventory_size := Vector2i.ONE
@export_file("*.png") var texture_path := ""
@export var price := 0.0
@export var required_permit := ""
@export var category := "none"
@export var rarity := 0
const Storage=preload("res://scripts/storage/storage_component.gd")
var tags: Array[String]=[]
var storage_component: Resource=Storage.new()
var storage: Vector2i:
	get:return storage_component.size
	set(value):storage_component.size=value

func has_storage() -> bool:
	return "storage" in tags and storage.x>0 and storage.y>0

var occupancy: Array[Vector2i] = []
var texture_binding: Dictionary = {}
var _texture: Texture2D
var texture: Texture2D:
	get:
		if _texture == null:
			_texture = preload("res://scripts/content/project_texture.gd").load_texture(texture_path) if not texture_path.is_empty() else null
		return _texture
func footprint(rotated: bool = false) -> Vector2i:
	return Vector2i(inventory_size.y, inventory_size.x) if rotated else inventory_size

func cell_offsets(rotated: bool = false, mirrored: bool = false) -> Array[Vector2i]:
	var source: Array[Vector2i] = occupancy.duplicate()
	if source.is_empty():
		for y in range(inventory_size.y):
			for x in range(inventory_size.x): source.append(Vector2i(x,y))
	var result: Array[Vector2i] = []
	for cell in source:
		if mirrored:cell.x = inventory_size.x-1-cell.x
		result.append(Vector2i(inventory_size.y-1-cell.y,cell.x) if rotated else cell)
	return result

static func from_data(data: Dictionary) -> Resource:
	var result = load("res://scripts/items/item_definition.gd").new()
	result.id = data.get("runtime_id",data.id)
	result.display_name = data.get("name",data.id)
	result.description = data.get("description","")
	result.inventory_size = Vector2i(int(data.get("width",1)),int(data.get("height",1)))
	for cell in data.get("cells",[]):result.occupancy.append(Vector2i(int(cell[0]),int(cell[1])))
	result.texture_binding = data.get("texture_binding",{}).duplicate(true)
	result.texture_path = data.get("texture","")
	result.price = float(data.get("price",0))
	result.required_permit = data.get("required_permit", "")
	result.category = data.get("category","none")
	result.rarity = int(data.get("rarity",0))
	result.tags.assign(data.get("tags",[]))
	result.storage_component=Storage.from_data(data.get("storage"))
	return result
