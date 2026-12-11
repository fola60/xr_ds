class_name DeviceGrip
extends Holdable
## wraps a placed device body so the player can grab and reposition it onto tables or the floor

const LAYER := 1 << 17
const HOLD_SIZE := 0.2
const MIN_SIZE := 0.1

var placeable: Placeable

var _shape := CollisionShape3D.new()
var _size := Vector3.ONE * MIN_SIZE
var _center := Vector3.ZERO


static func of(device: Node) -> DeviceGrip:
	for child in device.get_children():
		if child is Placeable and child.grip:
			return child.grip
	return null


func _ready() -> void:
	top_level = true
	process_priority = 100
	collision_layer = LAYER
	collision_mask = 0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	_shape.name = "CollisionShape3D"
	_shape.shape = BoxShape3D.new()
	add_child(_shape)
	_fit.call_deferred()


func body() -> Node3D:
	return placeable.body


func device() -> Device:
	return placeable.body as Device


func picked_up(by: Holder) -> void:
	super(by)
	placeable.lift()
	global_transform = Transform3D(_upright(body().global_basis), by.global_position)
	_apply_shape()


func release(from: Vector3) -> void:
	super(from)
	freeze = true
	_apply_shape()
	var target := body()
	var pos := Vector3(global_position.x, 0.0, global_position.z) if (target is UserDoor or target is Store) else global_position
	target.global_transform = Transform3D(_upright(global_basis), pos)
	placeable.drop_at(pos)


func exclusions() -> Array[RID]:
	var found: Array[RID] = [get_rid()]
	for node in body().find_children("*", "CollisionObject3D", true, false):
		found.append((node as CollisionObject3D).get_rid())
	return found


func _process(_delta: float) -> void:
	var target := body()
	if holder:
		var basis := _upright(global_basis).scaled(Vector3.ONE * _hold_scale())
		target.global_transform = Transform3D(basis, global_position - basis * _center)
	else:
		global_transform = target.global_transform


func _fit() -> void:
	var target := body()
	if target is Store:
		_size = Vector3(0.55, 0.16, 0.12)
		_center = Vector3(0.0, 1.35, 0.02)
		_apply_shape()
		return
	var inverse := target.global_transform.affine_inverse()
	var box := AABB()
	var found := false
	for node in target.find_children("*", "MeshInstance3D", true, false):
		if node is CanvasQuad or not (node as Node3D).is_visible_in_tree() or _in_ui(node, target):
			continue
		var part := inverse * (node as MeshInstance3D).global_transform * (node as MeshInstance3D).get_aabb()
		box = part if not found else box.merge(part)
		found = true
	if found:
		_size = box.size.max(Vector3.ONE * MIN_SIZE)
		_center = box.get_center()
	_apply_shape()


func _apply_shape() -> void:
	_shape.position = Vector3.ZERO if holder else _center
	(_shape.shape as BoxShape3D).size = _size * (_hold_scale() if holder else 1.0)


func _hold_scale() -> float:
	return minf(1.0, HOLD_SIZE / maxf(_size.x, maxf(_size.y, _size.z)))


func _in_ui(node: Node, body: Node) -> bool:
	var n := node
	while n and n != body:
		if n is PressableSurface or n is Holdable or n is Node3D and (n as Node3D).top_level:
			return true
		n = n.get_parent()
	return false


static func _upright(basis: Basis) -> Basis:
	var forward := -basis.z
	forward.y = 0.0
	return Basis.looking_at(forward) if forward.length() > 0.01 else Basis.IDENTITY
