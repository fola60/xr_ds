class_name SellBin
extends DropTarget

@export var store: Store


func can_accept(item: Holdable) -> bool:
	return item is PartCard


func accept(item: Holdable) -> void:
	store.sell(item)
