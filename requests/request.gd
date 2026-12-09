class_name Request
extends Area3D
## One request travelling to a Device. On arrival it hands itself to the device's receive().
## Requests are arrows gliding along the floor; when a server finishes one it becomes a ball
## that floats back the way it came (through every device it passed) to where it appeared.
##
## Blue is GET, orange is POST. Size shows which way the data goes:
## a GET is small going in and large coming back; a POST is large going in, a small ack back.
## A failed request comes back as a red jagged ball.

signal response_returned(payload: Dictionary) ## Reached its origin; the round trip is complete.

const KEY_COUNT := 10 ## How many different keys (users) exist.
const LIFT := 0.3

const LOOKS := {
	"GET": {"color": Color(0.3, 0.65, 1.0), "size": 0.053, "shape": "arrow"},
	"POST": {"color": Color(1.0, 0.55, 0.15), "size": 0.087, "shape": "arrow"},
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
var _waiting := false
var _wait_at := Vector3.ZERO


func _ready() -> void:
	_apply_look()


func _process(delta: float) -> void:
	if not _waiting and payload.has("sent_at") and not payload.has("finished_at"):
		payload["travel"] = payload.get("travel", 0.0) + delta
	if is_response:
		_process_response(delta)
		return
	if _waiting:
		_move_toward(_wait_at, delta)
		return
	if not is_instance_valid(target):
		queue_free()
		return
	if _move_toward(target.entry_point(self), delta):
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


func wait_at(point: Vector3) -> void:
	resume()
	_waiting = true
	_wait_at = point


## Shows it and lets it move again after waiting in a queue.
func resume() -> void:
	_waiting = false
	visible = true
	set_process(true)


## Turns it into the response and starts it back along the path it came.
## An error response means the request failed
func respond(error := false) -> void:
	if error:
		payload["error"] = true
	is_response = true
	resume()
	_return_path = hops.duplicate()
	_return_path.pop_back() # The device that answered; we're already there.
	_return_path.reverse()
	if _return_path.is_empty():
		_mark_finished() # The answering device was the source.
	_apply_look()


func _process_response(delta: float) -> void:
	while not _return_path.is_empty() and not is_instance_valid(_return_path[0]):
		_return_path.pop_front() # A device on the way back was sold; skip it.
	var destination := origin if _return_path.is_empty() else _return_path[0].global_position
	if not _move_toward(destination, delta):
		return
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


## Moves one step toward a point; returns true on arrival.
func _move_toward(point: Vector3, delta: float) -> bool:
	point.y = origin.y + (LIFT if is_response else 0.0)
	var to := point - global_position
	var step := speed * delta
	if to.length() <= step:
		global_position = point
		return true
	if not is_response:
		look_at(point)
	global_position += to.normalized() * step
	return false


func _apply_look() -> void:
	var key: String = payload.get("type", "GET") + ("_response" if is_response else "")
	if payload.get("error", false):
		key = "error_response"
	if key not in _meshes:
		_build_look(key)
	$MeshInstance3D.mesh = _meshes[key]
	$MeshInstance3D.material_override = _materials[key]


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
	mat.emission = look.color * 0.6
	_materials[key] = mat


static func _now() -> float:
	return GameState.clock
