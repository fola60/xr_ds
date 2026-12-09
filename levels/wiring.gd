class_name Wiring
extends Node3D

const WIDTH := 0.025
const HEIGHT := 0.008
const PICK_ANGLE := 12.0
const PICK_RANGE := 6.0
const DOOR_PORT := Vector3(0, 0.01, 0.5)
const DEVICE_PORT := Vector3(0.24, -0.49, 0.22)
const LINKED := Color(0.3, 0.85, 1.0)
const VALID := Color(0.4, 1.0, 0.5)
const LOOSE := Color(1.0, 1.0, 1.0, 0.6)

static var _box := BoxMesh.new()

var _ports: Array[WirePort] = []
var _cables: Array[MeshInstance3D] = []


func attach(node: Node3D) -> void:
	if not (node is UserDoor or node is LoadBalancer or node is Server):
		return
	var port := WirePort.new()
	port.wiring = self
	port.source = node
	port.position = DOOR_PORT if node is UserDoor else DEVICE_PORT
	node.add_child(port)
	_ports.append(port)


static func can_link(from: Node3D, to: Node3D) -> bool:
	if from is UserDoor:
		return to is Server or to is LoadBalancer
	if from is LoadBalancer:
		return to is Server
	if from is Server:
		return to is Database
	return false


func link(from: Node3D, to: Device) -> void:
	if from is UserDoor:
		from.source = to
	elif from is LoadBalancer:
		if to in from.downstream:
			from.disconnect_from(to)
		else:
			from.connect_to(to)
	elif from is Server:
		var had: bool = to in from.downstream
		for d in from.downstream.duplicate():
			if d is Database:
				from.disconnect_from(d)
		if not had:
			from.connect_to(to)


func pick(from: Node3D, origin: Vector3, dir: Vector3) -> Device:
	var best: Device = null
	var best_angle := deg_to_rad(PICK_ANGLE)
	for d: Device in get_tree().get_nodes_in_group(&"devices"):
		if d == from or d.is_queued_for_deletion() or not can_link(from, d):
			continue
		var to := d.global_position - origin
		var angle := dir.angle_to(to)
		if to.length() < PICK_RANGE and angle < best_angle:
			best = d
			best_angle = angle
	return best


func _process(_delta: float) -> void:
	var has_db := false
	for d in get_tree().get_nodes_in_group(&"devices"):
		has_db = has_db or d is Database
	for i in range(_ports.size() - 1, -1, -1):
		if not is_instance_valid(_ports[i]):
			_ports.remove_at(i)
		else:
			_ports[i].set_shown(not _ports[i].source is Server or has_db)
	var pairs := _links()
	while _cables.size() < pairs.size():
		_cables.append(cable())
	for i in _cables.size():
		_cables[i].visible = i < pairs.size()
		if i < pairs.size():
			place(_cables[i], pairs[i][0].global_position, pairs[i][1].global_position, LINKED)


func cable() -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _box
	mesh.top_level = true
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = mat
	add_child(mesh)
	return mesh


static func place(mesh: MeshInstance3D, a: Vector3, b: Vector3, color: Color) -> void:
	a.y = HEIGHT / 2.0
	b.y = HEIGHT / 2.0
	var length := a.distance_to(b)
	mesh.visible = length > 0.01
	if not mesh.visible:
		return
	(mesh.material_override as StandardMaterial3D).albedo_color = color
	mesh.global_transform = Transform3D(Basis.looking_at(b - a) * Basis.from_scale(Vector3(WIDTH, HEIGHT, length)), (a + b) / 2.0)


func _links() -> Array:
	var pairs := []
	for d: Device in get_tree().get_nodes_in_group(&"devices"):
		if not (d is LoadBalancer or d is Server):
			continue
		for to in d.downstream:
			if is_instance_valid(to):
				pairs.append([d, to])
	return pairs
