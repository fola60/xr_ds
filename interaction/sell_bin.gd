class_name SellBin
extends DropTarget

@export var store: Store


func can_accept(item: Holdable) -> bool:
	return item is PartCard or (item is DeviceGrip and (item as DeviceGrip).device() != null)


func accept(item: Holdable) -> void:
	store.sell((item as DeviceGrip).device() if item is DeviceGrip else item)
