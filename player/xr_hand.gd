class_name XRHand
extends Holder
## handles quest controller and hand tracking grab pinch raycast and haptic feedback

const PINCH_START := 0.025
const PINCH_END := 0.04
const POINT_RANGE := 4.0
const IDLE_RAY_RANGE := 2.0
const RAY_IDLE_COLOR := Color(1.0, 1.0, 1.0, 0.22)
const RAY_HIT_COLOR := Color(0.5, 0.85, 1.0, 0.85)

@export var aim: XRController3D

var _grabbing := false
var _triggering := false
var _pointing := {}
var _dragging: DragSurface
var _plug_aim := Vector3.INF
var _ray := MeshInstance3D.new()
var _ray_mat := StandardMaterial3D.new()
var _dot := MeshInstance3D.new()

@onready var _controller: XRController3D = get_parent()
@onready var _area: Area3D = $GrabArea


func _ready() -> void:
	_area.collision_mask |= DeviceGrip.LAYER
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.004, 0.004, 1.0)
	_ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ray_mat.albedo_color = RAY_IDLE_COLOR
	mesh.material = _ray_mat
	_ray.mesh = mesh
	_ray.top_level = true
	_ray.visible = false
	add_child(_ray)
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.008
	dot_mesh.height = 0.016
	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_mat.albedo_color = RAY_HIT_COLOR
	dot_mesh.material = dot_mat
	_dot.mesh = dot_mesh
	_dot.top_level = true
	_dot.visible = false
	add_child(_dot)


func _process(delta: float) -> void:
	_pointing = _point() if held == null and _dragging == null else {}
	var grabbing := _grab_pressed()
	if grabbing and not _grabbing:
		var panel: bool = not _pointing.is_empty() and _pointing.collider is PressableSurface
		var on_port: bool = _pinching() and panel and _pointing.collider is DragSurface
		if get_tree().paused or on_port or not (try_grab(_nearest_grabbable()) or not panel and try_grab(_pointing.get("collider"))):
			if _pinching():
				_press()
	elif not grabbing and _grabbing:
		drop()
	_grabbing = grabbing
	var triggering := _controller.is_button_pressed("trigger_click")
	if triggering and not _triggering:
		_press()
	_triggering = triggering
	if _dragging and not grabbing and not triggering:
		_dragging.end_drag()
		_dragging = null
		feedback(&"accept")
	elif _dragging:
		_dragging.drag(aim.global_position, -aim.global_basis.z)
	_show_ray()
	super(delta)


func feedback(kind: StringName) -> void:
	super(kind)
	match kind:
		&"grab":
			_pulse(0.3, 0.04)
		&"accept":
			_pulse(0.8, 0.12)
		&"drop":
			_pulse(0.15, 0.03)
		&"hover":
			_pulse(0.12, 0.02)
		&"press":
			_pulse(0.4, 0.03)
		&"fail":
			_pulse(0.5, 0.06)
			_pulse(0.5, 0.06, 0.12)


func _press() -> void:
	if _pointing.is_empty() or not _pointing.collider is PressableSurface:
		return
	_pointing.collider.press(_pointing.position)
	if _pointing.collider is DragSurface:
		_dragging = _pointing.collider
	feedback(&"press")


## casts the aim ray against pressable ui surfaces and grabbable objects
func _point() -> Dictionary:
	if aim == null or not aim.get_has_tracking_data():
		return {}
	var from := aim.global_position
	var paused := get_tree().paused
	var query := PhysicsRayQueryParameters3D.create(from, from - aim.global_basis.z * POINT_RANGE, PressableSurface.mask(get_tree()) if paused else 0xFFFFFFFF)
	query.collide_with_areas = true
	var exclude: Array[RID] = []
	for i in 8:
		query.exclude = exclude
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return {}
		if hit.collider is PressableSurface:
			if hit.collider.catches(hit.position):
				hit.collider.hover(hit.position)
				return hit
			exclude.append(hit.rid)
			continue
		if not paused:
			var thing := _grabbable(hit.collider)
			if thing:
				hit.collider = thing
				return hit
			if not hit.collider is Area3D:
				return {}
		exclude.append(hit.rid)
	return {}


func _find_target() -> DropTarget:
	_plug_aim = Vector3.INF
	if held is Plug:
		var aimed := _aimed_socket()
		if aimed:
			return aimed
	return super()


func _aimed_socket() -> Socket:
	if aim == null or not aim.get_has_tracking_data():
		return null
	var from := aim.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - aim.global_basis.z * POINT_RANGE, Socket.LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var exclude: Array[RID] = []
	for i in 4:
		query.exclude = exclude
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return null
		if hit.collider is Socket and hit.collider.can_accept(held):
			_plug_aim = hit.position
			return hit.collider
		exclude.append(hit.rid)
	return null


func _grabbable(thing: Node) -> Object:
	if thing is Socket:
		return null
	if thing.has_method("grab"):
		return thing
	var n := thing
	while n and not n is Device:
		n = n.get_parent()
	return DeviceGrip.of(n) if n and not thing is Area3D else null


## positions the idle or hit aim beam and tip dot along the aim ray
func _show_ray() -> void:
	if aim == null or not aim.get_has_tracking_data() or (held != null and not held is Plug):
		_ray.visible = false
		_dot.visible = false
		return
	var aiming := held is Plug and _plug_aim != Vector3.INF
	var has_hit := _dragging != null or not _pointing.is_empty() or aiming
	var from := aim.global_position
	var to: Vector3 = _dragging.drag_point() if _dragging else (_plug_aim if aiming else (_pointing.position if not _pointing.is_empty() else from - aim.global_basis.z * IDLE_RAY_RANGE))
	var length := from.distance_to(to)
	if length < 0.01:
		_ray.visible = false
		_dot.visible = false
		return
	_ray_mat.albedo_color = RAY_HIT_COLOR if has_hit else RAY_IDLE_COLOR
	_ray.visible = true
	_ray.global_transform = Transform3D(Basis.looking_at(to - from), (from + to) / 2.0).scaled_local(Vector3(1, 1, length))
	_dot.visible = has_hit
	if has_hit:
		_dot.global_position = to


func _grab_pressed() -> bool:
	return _controller.is_button_pressed("grip_click") or _pinching()


## checks thumb and index tip distance for hand tracking pinch state
func _pinching() -> bool:
	var side := "left" if _controller.tracker == &"left_hand" else "right"
	var tracker := XRServer.get_tracker("/user/hand_tracker/" + side) as XRHandTracker
	if tracker == null or not tracker.has_tracking_data or tracker.hand_tracking_source == XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER:
		return false
	var thumb := tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP).origin
	var index := tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin
	return thumb.distance_to(index) < (PINCH_END if _grabbing else PINCH_START)


func _nearest_grabbable() -> Object:
	var best: Node3D = null
	var candidates: Array = _area.get_overlapping_areas() + _area.get_overlapping_bodies()
	for c: Node3D in candidates:
		if c.has_method("grab") and (best == null or _dist(c) < _dist(best)):
			best = c
	return best


func _dist(node: Node3D) -> float:
	return global_position.distance_to(node.global_position)


func _pulse(amplitude: float, duration: float, delay := 0.0) -> void:
	_controller.trigger_haptic_pulse("haptic", 0.0, amplitude, duration, delay)
