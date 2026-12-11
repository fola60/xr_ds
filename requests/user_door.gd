class_name UserDoor
extends Node3D
## Portal where user requests enter as a Poisson process with configurable GET/POST mix and key skew.

const FLOOR_GAP := 0.015

@export var source: Device
@export var request_scene: PackedScene = preload("res://requests/request.tscn")
@export var rate := 1.0
@export_range(0.0, 1.0) var get_share := 1.0
@export var key_skew := 1.0
@export var request_mb := 0.0
@export var needs_data := false

var spawned := 0

var _next_in := 0.0
var _ramp: Tween


func _ready() -> void:
	var door_help := HelpButton.new("Internet", "User requests enter here. Blue arrows read data, orange arrows save data, and red shapes are failed answers. Keep this door connected or requests will fail.", true, Vector3(0.0, 0.16, 0.02))
	door_help.position = Vector3(0.20, 0.52, 0.0)
	add_child(door_help)
	var cable_help := HelpButton.new("Cables", "Cables carry traffic one way from Internet through your devices. Grab a plug and point at a glowing green socket to connect it.", true, Vector3(0.0, 0.16, 0.02))
	cable_help.position = Vector3(0.18, 0.12, 0.28)
	add_child(cable_help)


func _process(delta: float) -> void:
	if rate <= 0.0:
		return
	_next_in -= delta
	while _next_in <= 0.0:
		if is_instance_valid(source):
			_spawn()
		else:
			spawned += 1
			GameState.fail_unrouted()
		# Exponential inter-arrival time models a Poisson request stream at `rate` req/s.
		_next_in += -log(1.0 - randf()) / rate


func ramp_to(new_rate: float, seconds: float) -> void:
	if _ramp:
		_ramp.kill()
	_ramp = create_tween()
	_ramp.tween_property(self, "rate", new_rate, seconds)


func _spawn() -> void:
	var req: Request = request_scene.instantiate()
	# Power-law key skew: key_skew > 1 concentrates traffic on low-numbered "hot" user keys.
	req.payload = {"id": spawned, "type": "GET" if randf() < get_share else "POST", "key": mini(int(Request.KEY_COUNT * pow(randf(), key_skew)), Request.KEY_COUNT - 1)}
	if request_mb > 0.0:
		req.payload["mem_mb"] = request_mb
	if needs_data:
		req.payload["needs_data"] = true
	spawned += 1
	add_child(req)
	req.global_position = global_position + Vector3.UP * FLOOR_GAP
	req.origin = req.global_position
	Device.send(req, source)
