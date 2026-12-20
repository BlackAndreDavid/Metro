extends RefCounted

static func load_texture(path: String) -> Texture2D:
	# Editor-uploaded PNGs work immediately, without requiring a Godot import/restart.
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK: return ImageTexture.create_from_image(image)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
