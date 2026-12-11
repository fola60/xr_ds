class_name ShopItem
extends Resource
## One thing on the store wall: a device (a scene that appears in front of the store)
## or a server part (a card you take off the wall).

@export var display_name := "" ## Leave empty for parts to use the part's name.
@export var price := 0 ## For devices. Parts use their own price.
@export var scene: PackedScene ## Set for devices.
@export var part: ServerPart ## Set for parts.
@export var preview: PackedScene ## Devices: the model shown on the store wall. Parts use their own model.


func get_price() -> int:
	return part.price if part else price


func get_upkeep() -> int:
	if part:
		return part.upkeep
	var thing: Device = scene.instantiate()
	var cost := thing.upkeep()
	thing.free()
	return cost


func label() -> String:
	if display_name.is_empty() and part:
		return part.display_name
	return display_name


## Devices appear in the middle of the pad; parts go to its edge slots.
func is_large() -> bool:
	return part == null
