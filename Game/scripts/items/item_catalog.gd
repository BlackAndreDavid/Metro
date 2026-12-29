extends RefCounted
const Content = preload("res://scripts/content/content_registry.gd")
const Item = preload("res://scripts/items/item_definition.gd")
const Sheet = preload("res://scripts/items/item_sheet.gd")
static var sheet_path := Sheet.PATH
static var sheet_hash := ""
static var sheet_error := ""
static var overrides := {}

# Stage all rows first. A bad save must not partially replace a running catalogue.
static func read_overrides(source: Array) -> bool:
	if not FileAccess.file_exists(sheet_path): return false
	var digest := FileAccess.get_md5(sheet_path)
	if digest.is_empty() or sheet_hash == digest: return false
	sheet_hash = digest
	var ids := {}
	for entry in source: ids[entry.id] = true
	var reader := Sheet.new()
	var update := reader.read_table(ids, sheet_path)
	sheet_error = reader.error
	if not sheet_error.is_empty():
		push_warning("物品表未更新：" + sheet_error)
		return false
	overrides = update
	return true

static func update_from_sheet() -> bool:
	if not read_overrides(definitions.values()): return false
	reload()
	return true

static var definitions: Dictionary = {}
static var permits: Dictionary = {}
static var permit_errors: Array[String] = []
static var aliases: Dictionary = {}
static func reload() -> void:
	definitions.clear();aliases.clear()
	permits.clear()
	permit_errors.clear()
	var source: Array = Content.read_json("res://content/items.json").get("items",[])
	if sheet_hash.is_empty(): read_overrides(source)
	for data in source:
		data["reference_price"] = data.get("price", 0)
		if overrides.has(data.id):
			if overrides[data.id].texture != data.get("texture", ""): data.erase("texture_binding")
			data.merge(overrides[data.id], true)
		var key: String = data.get("runtime_id",data.id)
		definitions[key]=data;aliases[data.id]=key;aliases[key]=key
		for old in data.get("aliases",[]):aliases[old]=key
	for kind in definitions:
		var item: Dictionary = definitions[kind]
		var raw: Variant = item.get("required_permit", "")
		if raw == "" or item.get("deleted", false): continue
		var permit := runtime_id(str(raw))
		var certificate: Dictionary = definitions.get(permit, {})
		if not raw is String or certificate.is_empty() or certificate.get("deleted", false) or not certificate.get("enabled", true) or certificate.get("required_permit", "") != "" or permits.has(permit):
			permit_errors.append("物品 %s 的许可 ID 无效或重复：%s" % [kind, raw])
			continue
		if item.get("width",1) != 1 or item.get("height",1) != 1 or certificate.get("width",1) != 1 or certificate.get("height",1) != 1:
			permit_errors.append("管制物品 %s 和对应许可 %s 必须各占一格。" % [kind, permit])
			continue
		item.required_permit = permit
		permits[permit] = kind
	for error in permit_errors: push_warning(error)

static func reserved(id: String) -> bool:
	var item := definition(id)
	return item.get("required_permit", "") != "" or permits.has(runtime_id(id))

static func definition(id: String) -> Dictionary:
	if definitions.is_empty(): reload()
	return definitions.get(runtime_id(id),{})
static func runtime_id(id: String) -> String:
	if definitions.is_empty():reload()
	return aliases.get(id,id)
static func item_weight(weights: Dictionary, id: String) -> float:
	var current:String=definition(id).get("id",id)
	if weights.has(current):return float(weights[current])
	for key in weights:
		if runtime_id(key)==runtime_id(id):return float(weights[key])
	return 0.0
static func resources(refresh := true) -> Dictionary:
	if refresh: reload()
	var result := {}
	for id in definitions: result[id] = Item.from_data(definitions[id])
	for alias in aliases:result[alias]=result[aliases[alias]]
	return result
static func in_category(category: String) -> Array:
	if definitions.is_empty(): reload()
	var result := []
	for id in definitions:
		var data: Dictionary = definitions[id]
		if not reserved(id) and data.get("category") == category and data.get("enabled",true) and not data.get("deleted",false): result.append(id)
	return result
