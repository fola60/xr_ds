class_name DropPop
extends MeshInstance3D

const TIME := 0.35
const RADIUS := 0.035

var _material := StandardMaterial3D.new()


static func at(device: Device) -> void:
	var pop := DropPop.new()
	device.get_tree().current_scene.add_child(pop)
	pop.global_position = device.global_position + Vector3(randf_range(-0.08, 0.08), 0.15, randf_range(-0.08, 0.08))


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	mesh = sphere
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = PartVisuals.RED
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", Vector3.ONE * 3.0, TIME)
	tween.tween_property(_material, "albedo_color:a", 0.0, TIME)
	tween.chain().tween_callback(queue_free)
