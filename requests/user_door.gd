class_name UserDoor
extends Node3D

const FLOOR_GAP := 0.015

@export var source: Device
@export var request_scene: PackedScene = preload("res://requests/request.tscn")
@export var rate := 1.0
@export_range(0.0, 1.0) var get_share := 1.0

var spawned := 0

var _next_in := 0.0
var _ramp: Tween

@onready var _lane: Node3D = $Lane


func _process(delta: float) -> void:
	if not is_instance_valid(source):
		return
	var to := source.global_position - global_position
	to.y = 0.0
	if to.length() > 0.01:
		_lane.global_transform = Transform3D(Basis.looking_at(to) * Basis.from_scale(Vector3(1.0, 1.0, to.length())), global_position + to / 2.0)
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


func _spawn() -> void:
	var req: Request = request_scene.instantiate()
	req.payload = {"id": spawned, "type": "GET" if randf() < get_share else "POST", "key": randi() % Request.KEY_COUNT}
	spawned += 1
	add_child(req)
	req.global_position = global_position + Vector3.UP * FLOOR_GAP
	req.origin = req.global_position
	Device.send(req, source)
