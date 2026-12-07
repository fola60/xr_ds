class_name Holder
extends Node3D

var held: Holdable
var target: DropTarget

var _offset := Transform3D.IDENTITY


func _enter_tree() -> void:
	add_to_group(&"holders")


func _process(_delta: float) -> void:
	if held and not is_instance_valid(held):
		held = null
	if held:
		held.global_transform = _hold_transform()
	_aim_at(_find_target() if held else null)


func try_grab(thing: Object) -> bool:
	if held or thing == null or not thing.has_method("grab"):
		return false
	var item: Holdable = thing.grab(self)
	if item == null:
		return false
	held = item
	item.picked_up(self)
	_offset = global_transform.affine_inverse() * item.global_transform
	feedback(&"grab")
	return true


func drop() -> void:
	if held == null:
		return
	var item := held
	var spot := target
	_aim_at(null)
	held = null
	item.release(global_position)
	if spot and spot.can_accept(item):
		spot.accept(item)
		feedback(&"accept")
	else:
		feedback(&"fail" if spot else &"drop")


func lose_item() -> void:
	_aim_at(null)
	held = null


func feedback(_kind: StringName) -> void:
	pass


func _find_target() -> DropTarget:
	return held.find_target()


func _aim_at(next: DropTarget) -> void:
	if not is_instance_valid(target):
		target = null
	if next == target:
		return
	if target:
		target.end_preview(held)
	target = next
	if target:
		target.begin_preview(held)
		feedback(&"hover")


func _hold_transform() -> Transform3D:
	return global_transform * _offset
