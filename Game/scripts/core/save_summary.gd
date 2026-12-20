extends RefCounted
## Optional display cache for the slot picker. The save itself remains authoritative.

const SUFFIX := ".summary.json"

static func read(path: String) -> Dictionary:
	var save := FileAccess.open(path, FileAccess.READ)
	if save == null:
		return {"invalid": true} if FileAccess.file_exists(path) else {}
	var stamp := FileAccess.get_modified_time(path)
	var size := save.get_length()
	var cached := parse_object(FileAccess.get_file_as_string(path + SUFFIX)) if FileAccess.file_exists(path + SUFFIX) else {}
	if cached.get("bytes") == size and cached.get("modified") == stamp:
		var preview := fields(cached)
		if not preview.is_empty():
			return preview
	# Legacy or externally replaced saves need only their display fields.
	var preview := fields(parse_object(save.get_as_text()))
	if preview.is_empty():
		return {"invalid": true}
	if FileAccess.get_modified_time(path) == stamp:
		write_record(path, preview, size, stamp)
	return preview

static func parse_object(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) == OK and parser.data is Dictionary:
		return parser.data
	return {}

static func write(path: String, data: Dictionary) -> void:
	var preview := fields(data)
	if preview.is_empty():
		discard(path)
		return
	var save := FileAccess.open(path, FileAccess.READ)
	if save != null:
		write_record(path, preview, save.get_length(), FileAccess.get_modified_time(path))
	else:
		discard(path)

static func fields(data: Dictionary) -> Dictionary:
	var day: Variant = data.get("day")
	var station: Variant = data.get("station")
	if not (day is int or day is float) or not is_finite(day) or day < 1 or day > 100000 or day != floor(day):
		return {}
	if not station is String or station.is_empty():
		return {}
	return {"name": str(data.get("base_name", data.get("name", "未命名基地"))), "day": int(day), "station": station}

static func write_record(path: String, preview: Dictionary, size: int, stamp: int) -> void:
	var target := path + SUFFIX
	var temp := target + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		discard(path)
		return
	var record := preview.duplicate()
	record.bytes = size
	record.modified = stamp
	file.store_string(JSON.stringify(record))
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp, target)
	if error != OK:
		DirAccess.remove_absolute(temp)
		discard(path)

static func discard(path: String) -> void:
	if FileAccess.file_exists(path + SUFFIX):
		DirAccess.remove_absolute(path + SUFFIX)
