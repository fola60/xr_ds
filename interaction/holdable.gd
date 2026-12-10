class_name Holdable
extends RigidBody3D

var holder: Holder
var released_from := Vector3.ZERO


func grab(by: Holder) -> Holdable:
	if holder and holder != by:
		holder.lose_item()
	return self


func picked_up(by: Holder) -> void:
	holder = by
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true


func release(from: Vector3) -> void:
	holder = null
	released_from = from
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func exclusions() -> Array[RID]:
	return [get_rid()]


func find_target() -> DropTarget:
	var shape: CollisionShape3D = $CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var fallback: DropTarget = null
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var area = hit.collider
		if area is DropTarget and area.responds_to(self):
			if area.can_accept(self):
				return area
			if fallback == null:
				fallback = area
	return fallback
