extends RefCounted
## A script loaded by a standalone SceneTree test can precede autoload creation.
static var manager: Node

static func play(id: String, pan := 0.0) -> void:
	if is_instance_valid(manager): manager.play(id, pan)

static func result(id: String, success: bool) -> void:
	play(id if success else "ui_error")

static func zone(id: String) -> void:
	if is_instance_valid(manager): manager.zone(id)

static func local(node: Node, id: String, active: bool) -> void:
	if is_instance_valid(manager): manager.local(node, id, active)

