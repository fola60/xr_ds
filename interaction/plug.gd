class_name Plug
extends Holdable
## grabbable cable connector that unplugs on grab and snaps into a nearby valid socket on release

const SIZE := Vector3(0.1, 0.1, 0.14)
const TAIL := Vector3(0, 0, 0.07)
const REST_ALPHA := 0.25

var wiring: Wiring
var source: Node3D
var target: Device

var _material := StandardMaterial3D.new()
var _pin_material := StandardMaterial3D.new()


func _ready() -> void:
	mass = 0.2
	continuous_cd = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = SIZE
	add_child(shape)
	_material.roughness = 0.5
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_part(Vector3(0.09, 0.09, 0.1), Vector3(0, 0, 0.015), _material)
	_pin_material.albedo_color = Color(0.85, 0.75, 0.4)
	_pin_material.metallic = 0.8
	_pin_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for x: float in [-0.02, 0.02]:
		_part(Vector3(0.012, 0.012, 0.04), Vector3(x, 0, -0.055), _pin_material)
	set_color(Wiring.LOOSE)


func set_color(color: Color) -> void:
	var resting := target == null and holder == null
	var alpha := REST_ALPHA if resting else 1.0
	var next := Color(color.r, color.g, color.b, alpha)
	if _material.albedo_color != next:
		_material.albedo_color = next
	if not is_equal_approx(_pin_material.albedo_color.a, alpha):
		_pin_material.albedo_color.a = alpha


func tail() -> Vector3:
	return global_transform * TAIL


func picked_up(by: Holder) -> void:
	super(by)
	if target:
		wiring.unplug(self)


func release(from: Vector3) -> void:
	super(from)
	freeze = true


func find_target() -> DropTarget:
	var direct := super()
	if direct and direct.can_accept(self):
		return direct
	var near := wiring.socket_near(self, global_position)
	return near if near else direct


func _part(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	mesh.position = at
	mesh.material_override = material
	add_child(mesh)
