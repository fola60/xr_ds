class_name DropTarget
extends Area3D


func responds_to(item: Holdable) -> bool:
	return can_accept(item)


func can_accept(_item: Holdable) -> bool:
	return false


func accept(_item: Holdable) -> void:
	pass


func begin_preview(_item: Holdable) -> void:
	pass


func end_preview(_item: Holdable) -> void:
	pass
