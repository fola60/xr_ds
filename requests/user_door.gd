class_name UserDoor
extends Node3D

const FLOOR_GAP := 0.015

@export var source: Device
@export var request_scene: PackedScene = preload("res://requests/request.tscn")
@export var rate := 1.0
@export_range(0.0, 1.0) var get_share := 1.0
@export var key_skew := 1.0
@export var retries := false
@export var timeout := 3.0
@export var max_attempts := 3

var spawned := 0

var _next_in := 0.0
var _waiting: Array[Dictionary] = []
var _retry_at: Array[Dictionary] = []
var _ramp: Tween


func _process(delta: float) -> void:
	if not is_instance_valid(source):
		return
	if retries:
		_check_retries()
	if rate <= 0.0:
		return
	_next_in -= delta
	while _next_in <= 0.0:
		_spawn()
		_next_in += -log(1.0 - randf()) / rate


func ramp_to(new_rate: float, seconds: float) -> void:
	if _ramp:
		_ramp.kill()
	_ramp = create_tween()
	_ramp.tween_property(self, "rate", new_rate, seconds)


func _check_retries() -> void:
	var now := GameState.clock
	for i in range(_waiting.size() - 1, -1, -1):
		var payload: Dictionary = _waiting[i].payload
		if payload.has("finished_at"):
			_waiting.remove_at(i)
		elif now - float(_waiting[i].at) - float(payload.get("travel", 0.0)) > timeout:
			_waiting.remove_at(i)
			payload["gave_up"] = true
			var attempt: int = payload.get("attempt", 0) + 1
			var wait := _retry_delay(attempt)
			if attempt < max_attempts and wait >= 0.0:
				_retry_at.append({"at": now + wait, "type": payload.type, "key": payload.key, "attempt": attempt})
	for i in range(_retry_at.size() - 1, -1, -1):
		if now >= float(_retry_at[i].at):
			var retry: Dictionary = _retry_at[i]
			_retry_at.remove_at(i)
			_spawn({"type": retry.type, "key": retry.key, "attempt": retry.attempt})


func _retry_delay(attempt: int) -> float:
	if source is Gateway:
		return (source as Gateway).retry_delay(attempt)
	return Gateway.INSTANT_RETRY


func _spawn(payload := {}) -> void:
	var req: Request = request_scene.instantiate()
	if payload.is_empty():
		payload = {"type": "GET" if randf() < get_share else "POST", "key": mini(int(Request.KEY_COUNT * pow(randf(), key_skew)), Request.KEY_COUNT - 1)}
	payload["id"] = spawned
	req.payload = payload
	if retries:
		_waiting.append({"payload": payload, "at": GameState.clock})
	spawned += 1
	add_child(req)
	req.global_position = global_position + Vector3.UP * FLOOR_GAP
	req.origin = req.global_position
	Device.send(req, source)
