class_name LatencyJar
extends Node3D

const BALL := 0.018
const BASE := 0.06
const TUBE_RADIUS := 0.02
const SLIDE := 8.0
const DROP_HEIGHT := 0.15

var _arrivals: Array[Dictionary] = []
var _sorted: Array[Dictionary] = []
var _balls := MultiMesh.new()
var _median := _Marker.new("P50 median")
var _tail := _Marker.new("P99 slowest 1%")


func _ready() -> void:
	var height := BASE + GameState.WINDOW * BALL
	add_child(_mesh(_cylinder(TUBE_RADIUS, height), _glass(), height / 2.0 + BASE / 2.0))
	add_child(_mesh(_cylinder(0.08, BASE), _solid(Color(0.15, 0.16, 0.18)), BASE / 2.0))

	var sphere := SphereMesh.new()
	sphere.radius = BALL * 0.45
	sphere.height = BALL * 0.9
	sphere.radial_segments = 12
	sphere.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	sphere.material = mat
	_balls.transform_format = MultiMesh.TRANSFORM_3D
	_balls.use_colors = true
	_balls.mesh = sphere
	_balls.instance_count = GameState.WINDOW
	_balls.visible_instance_count = 0
	var balls := MultiMeshInstance3D.new()
	balls.multimesh = _balls
	add_child(balls)

	add_child(_median)
	add_child(_tail)
	GameState.latency_recorded.connect(_add)


func _process(delta: float) -> void:
	var t := minf(1.0, SLIDE * delta)
	for i in _sorted.size():
		var ball: Dictionary = _sorted[i]
		ball.y = lerpf(ball.y, _slot(i), t)
		_balls.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, ball.y, 0)))
		_balls.set_instance_color(i, _color(ball.latency))
	_balls.visible_instance_count = _sorted.size()
	_place(_median, 50, t)
	_place(_tail, 99, t)


func _add(latency: float) -> void:
	var ball := {"latency": latency, "y": _slot(GameState.WINDOW) + DROP_HEIGHT}
	_arrivals.append(ball)
	if _arrivals.size() > GameState.WINDOW:
		_sorted.erase(_arrivals.pop_front())
	var i := 0
	while i < _sorted.size() and _sorted[i].latency <= latency:
		i += 1
	_sorted.insert(i, ball)


func _place(marker: _Marker, percentile: int, t: float) -> void:
	marker.visible = not _sorted.is_empty()
	if not marker.visible:
		return
	var i := GameState.rank(percentile, _sorted.size())
	marker.position.y = lerpf(marker.position.y, _slot(i), t)
	var camera := get_viewport().get_camera_3d()
	if camera:
		var to := camera.global_position - marker.global_position
		marker.global_rotation.y = atan2(to.x, to.z)
	marker.set_ok(_sorted[i].latency <= GameState.sla_targets[percentile])


func _slot(i: int) -> float:
	return BASE + (i + 0.5) * BALL


func _color(latency: float) -> Color:
	if latency <= GameState.sla_targets[50]:
		return PartVisuals.GREEN
	if latency <= GameState.sla_targets[99]:
		return PartVisuals.AMBER
	return PartVisuals.RED


static func _cylinder(radius: float, height: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	return cylinder


static func _mesh(mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position.y = y
	return node


static func _glass() -> StandardMaterial3D:
	var mat := _solid(Color(0.75, 0.9, 1.0, 0.12))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _solid(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


class _Marker extends Node3D:
	var _ring := MeshInstance3D.new()
	var _label := Label3D.new()
	var _mat := StandardMaterial3D.new()

	func _init(text: String) -> void:
		var torus := TorusMesh.new()
		torus.inner_radius = TUBE_RADIUS + 0.004
		torus.outer_radius = TUBE_RADIUS + 0.012
		_ring.mesh = torus
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring.material_override = _mat
		add_child(_ring)
		_label.text = text
		_label.pixel_size = 0.0015
		_label.font_size = 32
		_label.outline_size = 8
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_label.position.x = TUBE_RADIUS + 0.03
		add_child(_label)
		set_ok(true)

	func set_ok(ok: bool) -> void:
		_mat.albedo_color = PartVisuals.GREEN if ok else PartVisuals.RED
		_label.modulate = _mat.albedo_color
