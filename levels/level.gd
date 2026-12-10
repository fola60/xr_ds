class_name Level
extends Node3D

const SETTLE := 8.0
const DROP_SPOT := Vector3(0, 0, 1.0)

@export_file("*.tscn") var next_level := ""
@export var starting_coins := 0
@export var intro_time := 3.0
@export var red_delay := 3.0
@export var p50_target := 1.0
@export var p99_target := 2.5
@export var survive_time := 150.0

var done := false
var time_in_beat := 0.0
var p99_red := false
var p99_green_for := 0.0
var time_left := 0.0

var wiring := Wiring.new()
var _menu := LevelMenu.new()

var _p99_red_for := 0.0

@onready var area: PlayArea = $PlayArea
@onready var door: UserDoor = $PlayArea/Users
@onready var store: Store = $PlayArea/Store


func _ready() -> void:
	XRMode.apply_environment($WorldEnvironment.environment, [$Floor/MeshInstance3D])
	GameInput.quick_restart = false
	GameInput.restart_requested.connect(_restart)
	GameInput.menu_requested.connect(_toggle_pause)
	add_child(_menu)
	_menu.resumed.connect(_toggle_pause)
	_menu.restarted.connect(_restart)
	_menu.level_chosen.connect(_go_to)
	_menu.next_chosen.connect(func() -> void: _go_to(Progress.index_of(scene_file_path) + 1))
	time_left = survive_time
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
	if done:
		return
	if GameState.run_over:
		fail("P%d ran out" % GameState.lost_on)
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		if goal_met():
			complete()
		else:
			fail(goal_text())
		return
	time_in_beat += delta
	if GameState.grace and time_in_beat >= SETTLE:
		GameState.grace = false
		GameState.forget()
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


func goal_met() -> bool:
	return true


func goal_text() -> String:
	return ""


func new_beat(grace := false) -> void:
	time_in_beat = 0.0
	_p99_red_for = 0.0
	p99_green_for = 0.0
	p99_red = false
	if GameState.grace and not grace:
		GameState.forget()
	GameState.grace = grace


func complete() -> void:
	_stop()
	Sfx.play(&"complete")
	Progress.finish(Progress.index_of(scene_file_path))
	_end(LevelMenu.Page.WON, "Survived %s" % LevelMenu.clock(survive_time))


func fail(reason := "") -> void:
	_stop()
	Sfx.play(&"fail_level")
	_end(LevelMenu.Page.LOST, reason)


func _end(page: LevelMenu.Page, detail: String) -> void:
	GameInput.quick_restart = true
	get_tree().paused = true
	_menu.open(($Player as Player).get_head(), maxi(0, Progress.index_of(scene_file_path)), page, detail)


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
	var front: Node3D = door.source
	if front is Gateway:
		front = (front as Gateway).target()
	if front is Server:
		found.append(front)
	elif front is LoadBalancer:
		for d in (front as LoadBalancer).downstream:
			if is_instance_valid(d) and d is Server and d.alive:
				found.append(d)
	return found


func rewire() -> void:
	var lb := balancer()
	var gateway: Gateway = null
	var db: Database = null
	for d in _devices():
		if d is Gateway:
			gateway = d
		elif d is Database:
			db = d
	if lb:
		door.source = lb
		for s in servers():
			lb.connect_to(s)
	if gateway:
		gateway.connect_to(door.source)
		door.source = gateway
	for s in servers():
		if db and s.data_store() == null:
			s.connect_to(db)


func _on_purchased(_item: ShopItem, thing: Node3D) -> void:
	if not thing is Device:
		return
	var spot := Placeable.new()
	spot.on_wall = false
	spot.half_width = 0.35
	thing.add_child(spot)
	if thing is Server:
		thing.server_name = "Server %s" % char(64 + servers().size())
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
	if done:
		return
	get_tree().paused = not get_tree().paused
	if get_tree().paused:
		_menu.open(($Player as Player).get_head(), maxi(0, Progress.index_of(scene_file_path)))
	else:
		_menu.close()


func _go_to(index: int) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(Progress.LEVELS[index].path)
