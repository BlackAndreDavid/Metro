@tool
extends RefCounted

const DIRECTORY := "res://content/ui_presets"

static func make(kind: int, seconds: float, displacement: Vector2, factor: float) -> Animation:
	var clip := Animation.new()
	clip.length = maxf(0.05, seconds)
	match kind:
		0: track(clip, ".:modulate:a", 0.0, 1.0)
		1: track(clip, ".:modulate:a", 1.0, 0.0)
		2: track(clip, ".:position", displacement, Vector2.ZERO)
		3: track(clip, ".:position", Vector2.ZERO, displacement)
		4: track(clip, ".:scale", Vector2.ONE, Vector2.ONE * factor)
		5: track(clip, ".:scale", Vector2.ONE * factor, Vector2.ONE)
	return clip

static func track(clip: Animation, path: NodePath, from: Variant, to: Variant) -> void:
	var index := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(index, path)
	clip.track_insert_key(index, 0, from, 0.55)
	clip.track_insert_key(index, clip.length, to)

static func bind(clip: Animation, component: Control) -> Animation:
	var copy := clip.duplicate(true) as Animation
	for index in copy.get_track_count():
		var path := str(copy.track_get_path(index))
		for key in copy.track_get_key_count(index):
			var value: Variant = copy.track_get_key_value(index, key)
			if path == ".:position":
				copy.track_set_key_value(index, key, component.position + value)
			elif path == ".:scale":
				copy.track_set_key_value(index, key, component.scale * value)
	return copy

static func normalize(clip: Animation, component: Control) -> Animation:
	var copy := clip.duplicate(true) as Animation
	for index in copy.get_track_count():
		var path := str(copy.track_get_path(index))
		for key in copy.track_get_key_count(index):
			var value: Variant = copy.track_get_key_value(index, key)
			if path == ".:position":
				copy.track_set_key_value(index, key, value - component.position)
			elif path == ".:scale":
				copy.track_set_key_value(index, key, value / component.scale)
	return copy
