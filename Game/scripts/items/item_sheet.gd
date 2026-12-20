extends RefCounted
## Read only the data cells of the first worksheet. Drawings are reference previews.
const PATH := "res://content/物品表.xlsx"
const ICONS := "res://assets/textures/items/"
const GRADES := ["绿", "黄", "橙", "红"]
const REQUIRED := ["物品名称", "稀有度", "物品描述", "贴图", "基准价", "物品ID"]
var error := ""

func read_table(base: Dictionary, path: String = PATH) -> Dictionary:
	error = ""
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		error = "无法读取 Excel 文件，请保存后再试。"
		return {}
	var strings := []
	if zip.file_exists("xl/sharedStrings.xml"):
		strings = _parse(zip.read_file("xl/sharedStrings.xml"), true, [])
	var rows := _parse(zip.read_file("xl/worksheets/sheet1.xml"), false, strings)
	zip.close()
	if not error.is_empty(): return {}
	var fields := {}
	var changes := {}
	for row: Dictionary in rows:
		if fields.is_empty():
			if not row.values().has("物品ID"): continue
			for key in row:
				fields[row[key]] = key
			for header in REQUIRED:
				if not fields.has(header):
					error = "表头缺少「%s」。" % header
					return {}
			continue
		var id := str(row.get(fields["物品ID"], "")).strip_edges()
		if id.is_empty() and str(row.get(fields["物品名称"], "")).is_empty(): continue
		if not base.has(id) or changes.has(id):
			error = "物品 ID 为空、重复或未注册：%s" % id
			return {}
		var title := str(row.get(fields["物品名称"], "")).strip_edges()
		var grade := GRADES.find(str(row.get(fields["稀有度"], "")).strip_edges())
		var price := str(row.get(fields["基准价"], "")).strip_edges()
		var icon := str(row.get(fields["贴图"], "")).strip_edges()
		if not icon.begins_with("res://"): icon = ICONS + icon
		if title.is_empty() or grade < 0 or not price.is_valid_float() or not is_finite(price.to_float()) or price.to_float() < 0:
			error = "%s 的名称、稀有度或基准价无效。" % id
			return {}
		if not icon.begins_with("res://assets/") or ".." in icon or "\\" in icon or icon.get_extension().to_lower() != "png" or not (FileAccess.file_exists(icon) or ResourceLoader.exists(icon)):
			error = "%s 找不到 PNG 贴图：%s" % [id, icon]
			return {}
		changes[id] = {"name": title, "description": str(row.get(fields["物品描述"], "")),
			"rarity": grade, "texture": icon, "price": price.to_float()}
	if changes.is_empty(): error = "请将物品清单放在第一张工作表，并保留原有表头。"
	return changes

# Excel shared strings, inline strings and plain cached cell values.
func _parse(data: PackedByteArray, shared: bool, strings: Array) -> Array:
	var xml := XMLParser.new()
	var result := []
	if data.is_empty() or xml.open_buffer(data) != OK:
		error = "无法读取工作表。"
		return []
	var row := {}
	var column := ""
	var text := ""
	var mode := ""
	var capture := false
	var closed := false
	while xml.read() == OK:
		var node := xml.get_node_type()
		if node == XMLParser.NODE_TEXT:
			if capture: text += xml.get_node_data()
			continue
		if node != XMLParser.NODE_ELEMENT and node != XMLParser.NODE_ELEMENT_END: continue
		var tag := xml.get_node_name().get_slice(":", xml.get_node_name().count(":"))
		if node == XMLParser.NODE_ELEMENT:
			if xml.is_empty():
				if shared and tag == "sst": closed = true
				if shared and tag == "si": result.append("")
				continue
			match tag:
				"row": row = {}
				"si": text = ""
				"c":
					text = ""
					mode = xml.get_named_attribute_value_safe("t")
					column = xml.get_named_attribute_value_safe("r").rstrip("0123456789")
				"v", "t": capture = true
		else:
			match tag:
				"v", "t": capture = false
				"si": result.append(text)
				"c":
					if mode == "s":
						if not text.is_valid_int() or int(text) < 0 or int(text) >= strings.size():
							error = "共享字符串无效。"
							return []
						text = strings[int(text)]
					row[column] = text
				"row": result.append(row)
				"worksheet", "sst": closed = true
	if not closed: error = "Excel 文件未写完。"
	return result
