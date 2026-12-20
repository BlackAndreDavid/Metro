@tool
extends Resource
## 所有散落物共用的闪光贴图，不影响背包图标和拾取范围。
@export var texture: Texture2D:
	set(value):
		texture = value
		emit_changed()
## 贴图长边的场景像素数，自动保持宽高比。
@export_range(4.0, 256.0, 1.0, "or_greater", "suffix:px") var size_px := 60.0:
	set(value):
		size_px = maxf(1.0, value)
		emit_changed()
## 完成一次明暗变化的秒数。设为 0 时常亮。
@export_range(0.0, 8.0, 0.1, "suffix:s") var pulse_seconds := 1.8

func display_size() -> Vector2:
	if texture == null: return Vector2.ZERO
	var raw := texture.get_size()
	return raw * size_px / maxf(1.0, maxf(raw.x, raw.y))

func opacity() -> float:
	if pulse_seconds <= 0.0 or Engine.is_editor_hint(): return 1.0
	return 0.8 + 0.2 * cos(Time.get_ticks_msec() * 0.001 * TAU / pulse_seconds)
