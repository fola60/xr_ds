class_name Watch
extends Node3D
## mounts the pixel watch on the left wrist or desktop camera and wakes it when tilted toward the head

const WRIST_HALF_WIDTH := 0.03
const WRIST_HALF_DEPTH := 0.022
const STRAP_WIDTH := 0.02
const CASE_RADIUS := 0.031
const CASE_HEIGHT := 0.009
const SCREEN := 0.058
const BACK_FROM_WRIST := 0.025
const CONTROLLER_BACK := 0.105
const CONTROLLER_LIFT := 0.032
const GRIP_TILT := PI / 4.0
const WAKE := 0.7
const SLEEP := 0.5
const WAKE_DISTANCE := 0.6
const DESKTOP_SPOT := Vector3(0.07, -0.05, -0.2)

var awake: bool:
	get: return visible and _view.awake

var _view := WatchView.new()

@onready var _player: Player = get_parent()


func _ready() -> void:
	top_level = true
	var strap := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.1
	torus.rings = 48
	strap.mesh = torus
	strap.material_override = _material(Color(0.1, 0.1, 0.11), 0.0, 0.85)
	strap.basis = Basis(Vector3(0, WRIST_HALF_DEPTH, 0), Vector3(STRAP_WIDTH / 0.2, 0, 0), Vector3(0, 0, -WRIST_HALF_WIDTH))
	add_child(strap)

	var body := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = CASE_RADIUS
	cylinder.bottom_radius = CASE_RADIUS
	cylinder.height = CASE_HEIGHT
	body.mesh = cylinder
	body.material_override = _material(Color(0.22, 0.23, 0.25), 0.8, 0.35)
	body.position.y = WRIST_HALF_DEPTH + CASE_HEIGHT / 2.0
	add_child(body)

	var screen := CanvasQuad.new()
	add_child(screen)
	var pixels := WatchView.GRID * WatchView.SCALE
	screen.setup(_view, Vector2i(pixels, pixels), Vector2(SCREEN, SCREEN))
	screen.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, WRIST_HALF_DEPTH + CASE_HEIGHT + 0.0005, 0))


func _process(_delta: float) -> void:
	var head := _player.get_head()
	var spot: Variant = _wrist() if XRMode.is_xr else _desktop(head)
	visible = spot != null
	if not visible:
		return
	global_transform = spot
	var to_head := head.global_position - global_transform * Vector3(0, WRIST_HALF_DEPTH, 0)
	var facing := global_basis.y.normalized().dot(to_head.normalized())
	_view.awake = to_head.length() < WAKE_DISTANCE and facing > (SLEEP if _view.awake else WAKE)


func _wrist() -> Variant:
	var hand := XRServer.get_tracker("/user/hand_tracker/left") as XRHandTracker
	if hand and hand.has_tracking_data:
		var origin := (_player.rig as Node3D).global_transform
		var wrist := origin * hand.get_hand_joint_transform(XRHandTracker.HAND_JOINT_WRIST).origin
		var middle := origin * hand.get_hand_joint_transform(XRHandTracker.HAND_JOINT_MIDDLE_FINGER_PHALANX_PROXIMAL).origin
		var index := origin * hand.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL).origin
		var pinky := origin * hand.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PINKY_FINGER_PHALANX_PROXIMAL).origin
		var forward := (middle - wrist).normalized()
		return _frame(wrist - forward * BACK_FROM_WRIST, forward, (index - pinky).cross(forward))
	var controller: XRController3D = _player.rig.get_node("LeftController")
	if not controller.get_has_tracking_data():
		return null
	var grip := controller.global_basis.orthonormalized() * Basis(Vector3.RIGHT, GRIP_TILT)
	return _frame(controller.global_position + grip.z * CONTROLLER_BACK + grip.x * CONTROLLER_LIFT, -grip.z, grip.x)


func _desktop(head: Node3D) -> Variant:
	if not Input.is_physical_key_pressed(KEY_TAB):
		return null
	var cam := head.global_basis.orthonormalized()
	var center := head.global_transform * DESKTOP_SPOT - cam.z * WRIST_HALF_DEPTH
	return Transform3D(Basis(cam.x, cam.z, -cam.y), center)


static func _frame(center: Vector3, forward: Vector3, dorsal: Vector3) -> Transform3D:
	var up := (dorsal - forward * dorsal.dot(forward)).normalized()
	return Transform3D(Basis(forward, up, forward.cross(up)), center)


static func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat
