class_name CoinJar
extends Node3D

const COIN_VALUE := 10
const COIN_RADIUS := 0.018
const COIN_HEIGHT := 0.005
const PER_LAYER := 7
const RING := 0.042
const JAR_RADIUS := 0.075
const JAR_HEIGHT := 0.3
const FLOOR := 0.02
const DROP := 0.15
const FALL_SPEED := 1.5
const GOLD := Color(1.0, 0.78, 0.2)

var _coins := MultiMesh.new()
var _heights: Array[float] = []
var _label := Label3D.new()


func _ready() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.9, 1.0, 0.15)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(_cylinder(JAR_RADIUS, JAR_HEIGHT, glass, JAR_HEIGHT / 2.0))
	var base := StandardMaterial3D.new()
	base.albedo_color = Color(0.15, 0.16, 0.18)
	add_child(_cylinder(JAR_RADIUS + 0.01, FLOOR, base, FLOOR / 2.0))

	var gold := StandardMaterial3D.new()
	gold.albedo_color = GOLD
	gold.metallic = 0.8
	gold.roughness = 0.3
	var coin := CylinderMesh.new()
	coin.top_radius = COIN_RADIUS
	coin.bottom_radius = COIN_RADIUS
	coin.height = COIN_HEIGHT
	coin.radial_segments = 16
	coin.material = gold
	_coins.transform_format = MultiMesh.TRANSFORM_3D
	_coins.mesh = coin
	_coins.instance_count = _capacity()
	_coins.visible_instance_count = 0
	var coins := MultiMeshInstance3D.new()
	coins.multimesh = _coins
	add_child(coins)

	_label.position.y = JAR_HEIGHT + 0.06
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.002
	_label.font_size = 48
	_label.outline_size = 10
	add_child(_label)


func _process(delta: float) -> void:
	var count := clampi(floori(GameState.coins / float(COIN_VALUE)), 0, _capacity())
	while _heights.size() < count:
		_heights.append(JAR_HEIGHT + DROP)
	_heights.resize(count)
	for i in count:
		var spot := _spot(i)
		_heights[i] = move_toward(_heights[i], spot.y, FALL_SPEED * delta)
		spot.y = _heights[i]
		var tilt := Basis(Vector3(sin(i), 0.0, cos(i)), 0.15)
		_coins.set_instance_transform(i, Transform3D(tilt * Basis(Vector3.UP, i * 0.7), spot))
	_coins.visible_instance_count = count
	_label.text = str(GameState.coins)
	_label.modulate = PartVisuals.RED if GameState.coins < 0 else GOLD


func _spot(i: int) -> Vector3:
	var layer := floori(i / float(PER_LAYER))
	var k := i % PER_LAYER
	var y := FLOOR + (layer + 0.5) * COIN_HEIGHT
	if k == 0:
		return Vector3(0.0, y, 0.0)
	var angle := k * TAU / (PER_LAYER - 1) + layer * 0.5
	return Vector3(cos(angle) * RING, y, sin(angle) * RING)


func _capacity() -> int:
	return floori((JAR_HEIGHT - FLOOR) / COIN_HEIGHT) * PER_LAYER


static func _cylinder(radius: float, height: float, mat: Material, y: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position.y = y
	return node
