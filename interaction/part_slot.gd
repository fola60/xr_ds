class_name PartSlot
extends DropTarget

@onready var server: Server = get_parent()


func responds_to(item: Holdable) -> bool:
	return item is PartCard


func can_accept(item: Holdable) -> bool:
	return item is PartCard and server.alive


func accept(item: Holdable) -> void:
	(item as PartCard).install_into(server)


func begin_preview(item: Holdable) -> void:
	server.preview_part((item as PartCard).part, can_accept(item))


func end_preview(_item: Holdable) -> void:
	server.clear_preview()
