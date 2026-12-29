@tool
extends Node2D
## 每个触发点独立记录次数。留空时使用场景节点路径。
@export var stable_id := ""
enum Mode { ENTER, INTERACT, PICKUP }
@export_enum("走近", "按 E 交互", "拾取成功") var trigger_mode := 0
## 指定剧情节点时优先使用此节点。留空沿用事件名与剧情表的优先级。
@export var dialogue_id := ""
@export var event_name := "ruins"
@export_enum("沿用剧情", "仅一次", "每天一次", "每次") var frequency := 0
@export_enum("沿用剧情", "随行字幕", "立绘") var presentation := 0
@export var resident_only := false
## 示例 done/F01 或 independent。
@export var required_flag := ""
## 要求随身携带的物品，可留空。
@export var required_item := ""
## 成功拾取区域内的指定物品才触发，留空为任意物品。
@export var pickup_kind := ""
@export var radius := 140.0:
	set(value):
		radius = maxf(1, value)
		queue_redraw()
# Accept the previous serialized property without writing two competing modes.
var require_interact: bool:
	get: return trigger_mode == Mode.INTERACT
	set(value): trigger_mode = Mode.INTERACT if value else Mode.ENTER
@export var interaction_caption := "查看"

func _validate_property(property: Dictionary) -> void:
	if not Engine.is_editor_hint(): return
	if property.name == "dialogue_id":
		var book: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/dialogue.json"))
		if book is Dictionary:
			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = "," + ",".join(book.nodes.keys())
	if property.name in ["pickup_kind", "required_item"]:
		var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/items.json"))
		if catalog is Dictionary:
			var ids := PackedStringArray([""])
			for item in catalog.items:
				if not item.get("deleted", false): ids.append(item.get("runtime_id", item.id))
			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = ",".join(ids)

func _ready() -> void:
	if not Engine.is_editor_hint(): add_to_group("metro_story_zones")

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(Rect2(-radius, -210, radius * 2, 210), Color(1, 0.7, 0.2, 0.23))
		draw_line(Vector2(-radius, 0), Vector2(radius, 0), Color.ORANGE, 4.0)
