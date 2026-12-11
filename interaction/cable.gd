class_name Cable
extends Node3D
## simulates a sagging rope between a source anchor and plug and renders its shell and wire meshes

const SEGMENT := 0.3
const MAX_SEGMENTS := 20
const SLACK := 0.15
const RADIUS := 0.04
const SIDES := 12
const SHELL := 0.6
const REST_SHELL := 0.18
const REST_WIRE := 0.22
const GAP := 0.05
const WIRE := 0.008
const WIRE_SIDES := 6
const SMOOTH := 4
const GRAVITY := 9.8
const DAMPING := 0.97
const ITERATIONS := 8
const SETTLED := 0.0000001
const SLEEP_AFTER := 10

var wiring: Wiring
var source: Node3D
var plug: Plug

var _points := PackedVector3Array()
var _previous := PackedVector3Array()
var _curve := PackedVector3Array()
var _length := 0.0
var _ends := PackedVector3Array([Vector3.INF, Vector3.INF])
var _still := 0
var _shell := MultiMesh.new()
var _wire := MultiMesh.new()
var _material := StandardMaterial3D.new()
var _wire_material := StandardMaterial3D.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_material.roughness = 0.55
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wire_material.albedo_color = Color(0.22, 0.23, 0.25)
	_wire_material.roughness = 0.7
	_wire_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_layer(_shell, _tube(RADIUS, SIDES), _material, MAX_SEGMENTS)
	_layer(_wire, _tube(WIRE, WIRE_SIDES), _wire_material, MAX_SEGMENTS * SMOOTH)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(source) or not is_instance_valid(plug):
		return
	var resting := plug.target == null and plug.holder == null
	var color := Color(Wiring.color_of(plug), REST_SHELL if resting else SHELL)
	if _material.albedo_color != color:
		_material.albedo_color = color
	var wire_alpha := REST_WIRE if resting else 1.0
	if not is_equal_approx(_wire_material.albedo_color.a, wire_alpha):
		_wire_material.albedo_color.a = wire_alpha
	var a := wiring.anchor(self)
	var b := plug.tail()
	var moved := a.distance_squared_to(_ends[0]) + b.distance_squared_to(_ends[1]) > SETTLED
	if not moved and _still > SLEEP_AFTER:
		return
	_ends[0] = a
	_ends[1] = b
	var gap := a.distance_to(b)
	var length := gap + maxf(SLACK, gap * 0.06)
	var count := clampi(ceili(length / SEGMENT), 1, MAX_SEGMENTS)
	if _points.size() != count + 1:
		_resample(count, a, b)
	var motion := _simulate(a, b, length / count, minf(delta, 1.0 / 30.0))
	_still = 0 if moved or motion > SETTLED else _still + 1
	_smooth()
	_draw()


func has_path() -> bool:
	return _curve.size() >= 2


func length() -> float:
	return _length


func point_at(distance: float) -> Vector3:
	for i in _curve.size() - 1:
		var span := _curve[i].distance_to(_curve[i + 1])
		if distance <= span:
			return _curve[i].lerp(_curve[i + 1], distance / span if span > 0.0 else 0.0)
		distance -= span
	return _curve[_curve.size() - 1]


func _smooth() -> void:
	_curve.resize(0)
	var last := _points.size() - 1
	for i in last:
		var p0 := _points[maxi(i - 1, 0)]
		var p1 := _points[i]
		var p2 := _points[i + 1]
		var p3 := _points[mini(i + 2, last)]
		for k in SMOOTH:
			_curve.append(p1.cubic_interpolate(p2, p0, p3, float(k) / SMOOTH))
	_curve.append(_points[last])
	_length = 0.0
	for i in _curve.size() - 1:
		_length += _curve[i].distance_to(_curve[i + 1])


func _simulate(a: Vector3, b: Vector3, rest: float, delta: float) -> float:
	var last := _points.size() - 1
	var fall := Vector3.DOWN * GRAVITY * delta * delta
	var motion := 0.0
	for i in range(1, last):
		var p := _points[i]
		var step := (p - _previous[i]) * DAMPING
		motion = maxf(motion, step.length_squared())
		_points[i] = p + step + fall
		_previous[i] = p
	_points[0] = a
	_points[last] = b
	for _k in ITERATIONS:
		for i in last:
			var offset := _points[i + 1] - _points[i]
			var distance := offset.length()
			if distance < 0.0001:
				continue
			var fix := offset * ((distance - rest) / distance)
			if i == 0:
				_points[i + 1] -= fix
			elif i + 1 == last:
				_points[i] += fix
			else:
				_points[i] += fix * 0.5
				_points[i + 1] -= fix * 0.5
		for i in range(1, last):
			if _points[i].y < RADIUS:
				_points[i].y = RADIUS
	_points[0] = a
	_points[last] = b
	return motion


func _resample(count: int, a: Vector3, b: Vector3) -> void:
	var old := _points
	_points = PackedVector3Array()
	if old.size() < 2:
		for i in count + 1:
			_points.append(a.lerp(b, float(i) / count))
	else:
		var total := 0.0
		for i in old.size() - 1:
			total += old[i].distance_to(old[i + 1])
		var j := 0
		var walked := 0.0
		for i in count + 1:
			var want := total * i / count
			while j < old.size() - 2 and walked + old[j].distance_to(old[j + 1]) < want:
				walked += old[j].distance_to(old[j + 1])
				j += 1
			var span := old[j].distance_to(old[j + 1])
			_points.append(old[j].lerp(old[j + 1], clampf((want - walked) / span, 0.0, 1.0) if span > 0.0 else 0.0))
	_previous = _points.duplicate()
	_still = 0


func _draw() -> void:
	var shown := 0
	for i in _points.size() - 1:
		var a := _points[i]
		var b := _points[i + 1]
		var span := a.distance_to(b)
		if span <= GAP * 2.0:
			continue
		var along := (b - a) / span
		_shell.set_instance_transform(shown, _span(a + along * GAP / 2.0, b - along * GAP / 2.0))
		shown += 1
	_shell.visible_instance_count = shown
	for i in _curve.size() - 1:
		_wire.set_instance_transform(i, _span(_curve[i], _curve[i + 1]))
	_wire.visible_instance_count = _curve.size() - 1


static func _span(a: Vector3, b: Vector3) -> Transform3D:
	var along := b - a
	var up := along.normalized() if along.length_squared() > 0.0 else Vector3.UP
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	return Transform3D(Basis(side, along, side.cross(up)), (a + b) / 2.0)


static func _tube(radius: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 1.0
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh


func _layer(multi: MultiMesh, mesh: Mesh, material: Material, count: int) -> void:
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	multi.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
