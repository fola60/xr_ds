class_name Level
extends Node3D

const NEXT_DELAY := 5.0
const DROP_SPOT := Vector3(0, 0, 1.0)

@export_file("*.tscn") var next_level := ""
@export var starting_coins := 0
@export var intro_time := 3.0
@export var red_delay := 3.0
@export var shared_data := true
@export var p50_target := 1.0
@export var p99_target := 2.5

var done := false
var time_in_beat := 0.0
var p99_red := false
var p99_green_for := 0.0

var wiring := Wiring.new()

var _p99_red_for := 0.0
var _next_in := -1.0

@onready var area: PlayArea = $PlayArea
@onready var door: UserDoor = $PlayArea/Users
@onready var store: Store = $PlayArea/Store


func _ready() -> void:
	XRMode.apply_environment($WorldEnvironment.environment, [$Floor/MeshInstance3D])
	GameInput.quick_restart = false
	GameInput.restart_requested.connect(_restart)
	GameInput.menu_requested.connect(_toggle_pause)
	store.purchased.connect(_on_purchased)
	GameState.start_run({50: p50_target, 99: p99_target}, starting_coins)
	door.rate = 0.0
	add_child(wiring)
	wiring.attach(door)
	for d in _devices():
		wiring.attach(d)
	rewire()
	begin()


func _process(delta: float) -> void:
	if _next_in >= 0.0:
		_next_in -= delta
		if _next_in < 0.0:
			get_tree().change_scene_to_file(next_level)
	if done:
		return
	if GameState.run_over:
		fail()
		return
	time_in_beat += delta
	var over: bool = GameState.percentiles[99] > GameState.sla_targets[99]
	_p99_red_for = _p99_red_for + delta if over else 0.0
	p99_green_for = 0.0 if over else p99_green_for + delta
	p99_red = _p99_red_for >= red_delay
	step(delta)


func begin() -> void:
	pass


func step(_delta: float) -> void:
	pass


func bought(_thing: Device) -> void:
	pass


func new_beat(grace := false) -> void:
	time_in_beat = 0.0
	_p99_red_for = 0.0
	p99_green_for = 0.0
	p99_red = false
	GameState.grace = grace
	GameState.p50_failing_for = 0.0


func complete() -> void:
	_stop()
	if next_level.is_empty():
		GameInput.quick_restart = true
	else:
		_next_in = NEXT_DELAY


func fail() -> void:
	_stop()
	GameInput.quick_restart = true


func servers() -> Array[Server]:
	var found: Array[Server] = []
	for d in _devices():
		if d is Server:
			found.append(d)
	return found


func balancer() -> LoadBalancer:
	for d in _devices():
		if d is LoadBalancer:
			return d
	return null


func served() -> Array[Server]:
	var found: Array[Server] = []
	if door.source is Server:
		found.append(door.source)
	elif door.source is LoadBalancer:
		for d in (door.source as LoadBalancer).downstream:
			if is_instance_valid(d) and d is Server and d.alive:
				found.append(d)
	return found


func rewire() -> void:
	var lb := balancer()
	if lb:
		door.source = lb
		for s in servers():
			lb.connect_to(s)


func _on_purchased(_item: ShopItem, thing: Node3D) -> void:
	if not thing is Device:
		return
	var spot := Placeable.new()
	spot.on_wall = false
	spot.half_width = 0.35
	spot.handle_spot = Vector3(0, -0.49, 0.25)
	thing.add_child(spot)
	if thing is Server:
		thing.server_name = "Server %s" % char(64 + servers().size())
		if shared_data:
			for key in Request.KEY_COUNT:
				thing.stored_keys[key] = true
	area.planner.scan()
	area.planner.settle(spot, store.global_transform * DROP_SPOT)
	wiring.attach(thing)
	bought(thing)


func _devices() -> Array[Device]:
	var found: Array[Device] = []
	for d: Device in get_tree().get_nodes_in_group(&"devices"):
		if not d.is_queued_for_deletion():
			found.append(d)
	return found


func _stop() -> void:
	done = true
	GameState.grace = true
	door.ramp_to(0.0, 0.01)


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
