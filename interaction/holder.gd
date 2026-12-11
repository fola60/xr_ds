class_name Holder
extends Node3D
## base hand holder that grabs holdables flies them into hand and previews drop targets

const FLY_TIME := 0.2
const NEAR := 0.15

var held: Holdable
var target: DropTarget

var _offset := Transform3D.IDENTITY
var _from := Transform3D.IDENTITY
var _fly := 0.0


func _enter_tree() -> void:
	add_to_group(&"holders")


func _process(delta: float) -> void:
	if held and not is_instance_valid(held):
		held = null
	if held:
		_fly = maxf(0.0, _fly - delta)
		var t := ease(1.0 - _fly / FLY_TIME, -2.0)
		held.global_transform = _from.interpolate_with(_hold_transform(), t) if _fly > 0.0 else _hold_transform()
	_aim_at(_find_target() if held else null)


func try_grab(thing: Object) -> bool:
	if held or thing == null or not thing.has_method("grab"):
		return false
	var item: Holdable = thing.grab(self)
	if item == null:
		return false
	held = item
	_from = item.global_transform
	item.picked_up(self)
	_offset = global_transform.affine_inverse() * item.global_transform
	_fly = 0.0
	if _from.origin.distance_to(global_position) > NEAR:
		_offset.origin = Vector3.ZERO
		_fly = FLY_TIME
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


func feedback(kind: StringName) -> void:
	Sfx.feedback(kind, global_position)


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
