class_name ShopButton
extends Area3D

var store: Store
var item: ShopItem


func grab(by: Holder) -> Holdable:
	var thing := store.buy(item, global_position)
	if thing == null:
		by.feedback(&"fail")
		return null
	if thing is Holdable:
		return thing
	var grip := DeviceGrip.of(thing)
	if grip:
		return grip
	by.feedback(&"accept")
	return null
