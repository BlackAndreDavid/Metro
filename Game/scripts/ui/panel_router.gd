@tool
extends Node

var history: Array[Control] = []

func apply(action: int, source: Control, target: Control) -> void:
	match action:
		1:
			if is_instance_valid(target):
				target.show()
		2:
			var panel := target if is_instance_valid(target) else source
			if is_instance_valid(panel):
				panel.hide()
		3:
			if is_instance_valid(source) and is_instance_valid(target) and source != target:
				history.append(source)
				source.hide()
				target.show()
		4:
			while not history.is_empty():
				var prior: Control = history.pop_back()
				if not is_instance_valid(prior):
					continue
				if is_instance_valid(source):
					source.hide()
				prior.show()
				break
