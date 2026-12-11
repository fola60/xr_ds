class_name Socket
extends DropTarget
## drop target around a device that glows green when a compatible plug is held or aimed at it

const LAYER := 1 << 18
const GROW := 0.04

var wiring: Wiring
var hinted := false

var _preview: Holdable
var _shape := CollisionShape3D.new()
var _glow := MeshInstance3D.new()
var _material := StandardMaterial3D.new()

@onready var device: Device = get_parent()


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	_shape.shape = BoxShape3D.new()
	add_child(_shape)
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.mesh = BoxMesh.new()
	_glow.material_override = _material
	_glow.top_level = true
	_glow.visible = false
	add_child(_glow)


func fit(box: AABB) -> void:
	_shape.position = box.get_center()
	(_shape.shape as BoxShape3D).size = box.size + Vector3.ONE * GROW
	(_glow.mesh as BoxMesh).size = (_shape.shape as BoxShape3D).size


func grab(by: Holder) -> Holdable:
	var grip := DeviceGrip.of(device)
	return grip.grab(by) if grip else null


func responds_to(item: Holdable) -> bool:
	return item is Plug


func can_accept(item: Holdable) -> bool:
	return item is Plug and wiring.can_plug(item, device)


func accept(item: Holdable) -> void:
	wiring.plug_in(item, device)


func distance_to(point: Vector3) -> float:
	var t := _shape.global_transform
	var half := (_shape.shape as BoxShape3D).size / 2.0
	var local := t.affine_inverse() * point
	local.y = minf(local.y, half.y)
	return (t * local).distance_to(t * local.clamp(-half, half))


func hint(on: bool) -> void:
	if hinted == on and not hinted:
		return
	hinted = on
	_show()


func begin_preview(item: Holdable) -> void:
	_preview = item
	_show()


func end_preview(_item: Holdable) -> void:
	_preview = null
	_show()


func _show() -> void:
	_glow.visible = hinted or _preview != null
	if _preview:
		_material.albedo_color = Color(Wiring.VALID if can_accept(_preview) else PartVisuals.RED, 0.25)
	elif hinted:
		_material.albedo_color = Color(Wiring.VALID, 0.08)
	_glow.global_transform = _shape.global_transform
