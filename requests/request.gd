class_name Request
extends Area3D
## One request travelling to a Device. On arrival it hands itself to the device's receive().
## Requests are arrows gliding along the floor; when a server finishes one it becomes a ball
## that floats back the way it came (through every device it passed) to where it appeared.
##
## Blue is GET, orange is POST.
## A failed request comes back as a red jagged ball.

signal response_returned(payload: Dictionary) ## Reached its origin; the round trip is complete.

const KEY_COUNT := 100 ## How many different keys (users) exist.
const LIFT := 0.3

const LOOKS := {
	"GET": {"color": Color(0.3, 0.65, 1.0), "size": 0.06, "shape": "arrow"},
	"POST": {"color": Color(1.0, 0.55, 0.15), "size": 0.06, "shape": "arrow"},
	"GET_response": {"color": Color(0.6, 0.85, 1.0), "size": 0.087, "shape": "ball"},
	"POST_response": {"color": Color(1.0, 0.8, 0.5), "size": 0.04, "shape": "ball"},
	"error_response": {"color": Color(1.0, 0.15, 0.15), "size": 0.073, "shape": "jagged"},
}

static var _meshes := {} ## Built once per look and shared by every request.
static var _materials := {}

@export var speed := 3.0
var target: Device
var payload := {"id": 0, "type": "GET"}
var origin := Vector3.ZERO ## Where it appeared; the response flies back here.
var hops: Array[Device] = [] ## Every device it arrived at, in order. hops[0] is the source.
var is_response := false

var _return_path: Array[Device] = [] ## Devices still to pass through on the way back.
var _back_from: Node3D
var _leg_to: Node3D
var _ride: Cable
var _ride_at := 0.0
var _ride_back := false
var _waiting := false
var _wait_at := Vector3.ZERO
var _wait_high := false


func _ready() -> void:
	_apply_look()


func _process(delta: float) -> void:
	if not _waiting and payload.has("sent_at") and not payload.has("finished_at"):
		payload["travel"] = payload.get("travel", 0.0) + delta
	if is_response:
		_process_response(delta)
		return
	if _waiting:
		_move_toward(_wait_at, delta, _wait_high)
		return
	if not is_instance_valid(target):
		queue_free()
		return
	var raw_prev: Variant = hops.back() if not hops.is_empty() else get_parent()
	var prev: Node3D = raw_prev if is_instance_valid(raw_prev) else null
	if _travel(prev, target, target.entry_point(self), delta):
		# Latency starts when the request first reaches a device (the source), not when it
		# appears: how far it fell isn't something the player can fix.
		if not payload.has("sent_at"):
			payload["sent_at"] = _now()
		hops.append(target)
		var device := target
		target = null # Arrive once; the device decides what happens next.
		device.receive(self)


## Hides it and stops it moving while it waits in a server's queue.
func park() -> void:
	visible = false
	set_process(false)


func wait_at(point: Vector3, high := false) -> void:
	resume()
	_waiting = true
	_wait_at = point
	_wait_high = high


## Shows it and lets it move again after waiting in a queue.
func resume() -> void:
	_waiting = false
	visible = true
	set_process(true)


## Whether this request has waited longer than the client timeout.
func is_expired() -> bool:
	if payload.get("background", false) or not payload.has("sent_at") or payload.has("finished_at"):
		return false
	return _now() - float(payload["sent_at"]) - float(payload.get("travel", 0.0)) > GameState.request_timeout


## Turns it into the response and starts it back along the path it came.
## An error response means the request failed
func respond(error := false) -> void:
	if not error and is_expired():
		error = true
		GameState.note(["Requests timed out", "Answers took longer than %ds. Reduce queueing or add capacity." % roundi(GameState.request_timeout)])
	if error:
		payload["error"] = true
	is_response = true
	resume()
	_return_path = hops.duplicate()
	_back_from = _return_path.pop_back() # The device that answered; we're already there.
	_return_path.reverse()
	if _return_path.is_empty():
		_mark_finished() # The answering device was the source.
	_apply_look()


func _process_response(delta: float) -> void:
	while not _return_path.is_empty() and not is_instance_valid(_return_path[0]):
		_return_path.pop_front() # A device on the way back was sold; skip it.
	var destination := origin if _return_path.is_empty() else _return_path[0].global_position
	var toward: Node3D = get_parent() if _return_path.is_empty() else _return_path[0]
	var from: Node3D = _back_from if is_instance_valid(_back_from) else null
	if not _travel(from, toward, destination, delta):
		return
	_back_from = toward
	if _return_path.is_empty():
		_mark_finished() # In case the source vanished before we passed it.
		response_returned.emit(payload)
		queue_free()
	elif _return_path.pop_front() == hops[0]:
		_mark_finished()


## Latency stops when the response leaves the source, the edge of the player's system.
## The flight back up varies with spawn position, like the fall, so it doesn't count.
func _mark_finished() -> void:
	if not payload.has("finished_at"):
		payload["finished_at"] = _now()


func _travel(from: Node3D, to: Node3D, point: Vector3, delta: float) -> bool:
	if to != _leg_to:
		_leg_to = to
		_ride = _cable(from, to)
		_ride_at = 0.0
	if is_instance_valid(_ride) and _ride.has_path():
		_ride_at += speed * delta
		var length := _ride.length()
		if _ride_at < length:
			var at := length - _ride_at if _ride_back else _ride_at
			var next := _ride.point_at(at + (-0.02 if _ride_back else 0.02))
			global_position = _ride.point_at(at)
			if not is_response and global_position.distance_to(next) > 0.001:
				look_at(next)
			_fit_inside(true)
			return false
		_ride = null
		_leg_to = null
		return true
	_fit_inside(false)
	if _move_toward(point, delta):
		_leg_to = null
		return true
	return false


func _cable(from: Node3D, to: Node3D) -> Cable:
	var wiring := get_tree().get_first_node_in_group(&"wiring") as Wiring
	if wiring == null or not is_instance_valid(from) or not is_instance_valid(to):
		return null
	_ride_back = false
	var found := wiring.cable_between(from, to)
	if found == null:
		_ride_back = true
		found = wiring.cable_between(to, from)
	return found


func _size_scale() -> float:
	var mb := float(payload.get("mem_mb", 0.0))
	return 1.0 + clampf(mb / 250.0, 0.0, 2.0) * 0.7


func _fit_inside(riding: bool) -> void:
	var size: float = LOOKS.get(_look_key(), LOOKS["GET"]).size
	var base := minf(1.0, Cable.RADIUS * 1.6 / size) if riding else 1.0
	$MeshInstance3D.scale = Vector3.ONE * base * _size_scale()


## Moves one step toward a point; returns true on arrival.
func _move_toward(point: Vector3, delta: float, high := false) -> bool:
	if not high:
		point.y = origin.y + (LIFT if is_response else 0.0)
	var to := point - global_position
	var step := speed * delta
	if to.length() <= step:
		global_position = point
		return true
	if not is_response and Vector2(to.x, to.z).length() > 0.01:
		look_at(point)
	global_position += to.normalized() * step
	return false


func _look_key() -> String:
	var key: String = payload.get("type", "GET") + ("_response" if is_response else "")
	if payload.get("error", false):
		key = "error_response"
	return key


func _apply_look() -> void:
	var key := _look_key()
	if key not in _meshes:
		_build_look(key)
	$MeshInstance3D.mesh = _meshes[key]
	$MeshInstance3D.material_override = _materials[key]
	$MeshInstance3D.scale = Vector3.ONE * _size_scale()


static func _build_look(key: String) -> void:
	var look: Dictionary = LOOKS.get(key, LOOKS["GET"])
	var size: float = look.size
	if look.shape == "arrow":
		var arrow := PrismMesh.new()
		arrow.size = Vector3(size * 0.8, size, 0.017)
		_meshes[key] = arrow
	else:
		var ball := SphereMesh.new()
		ball.radius = size / 2.0
		ball.height = size
		if look.shape == "jagged":
			ball.radial_segments = 5
			ball.rings = 2
		_meshes[key] = ball
	var mat := StandardMaterial3D.new()
	mat.albedo_color = look.color
	mat.emission_enabled = true
	mat.emission = look.color
	mat.emission_energy_multiplier = 2.0
	_materials[key] = mat


static func _now() -> float:
	return GameState.clock
