class_name Level
extends Node3D
## base level controller managing traffic beats goals upkeep timers menus and wiring

const SETTLE := 8.0
const DROP_SPOT := Vector3(0, 0, 1.0)
const WARN := 15.0

@export_file("*.tscn") var next_level := ""
@export var starting_coins := 0
@export var intro_time := 3.0
@export var red_delay := 3.0
@export var p50_target := 1.0
@export var p99_target := 2.5
@export var request_timeout := GameState.DEFAULT_TIMEOUT
@export var coin_payout := 10
@export var survive_time := 150.0
@export var timed := true

var done := false
var time_in_beat := 0.0
var p99_red := false
var p99_green_for := 0.0
var time_left := 0.0
var goals: Array[Goal] = []
var events: Array[Dictionary] = []

var wiring := Wiring.new()
var _menu := LevelMenu.new()

var _p99_red_for := 0.0
var _cost_clock := 0.0
var _cost_spent := 0.0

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
	GameState.start_run({50: p50_target, 99: p99_target}, starting_coins, request_timeout, coin_payout)
	door.rate = 0.0
	add_child(wiring)
	wiring.attach(door)
	for d in _devices():
		wiring.attach(d)
		d.add_child(DevicePanel.new(d))
	rewire()
	begin()
	if goals.is_empty():
		goals = [survive_goal()]
	door.find_child("SlaBoard", true, false).add_child(GoalBoard.new(self))
	add_child(WaveBanner.new(self))
	if not brief().is_empty():
		_show_intro.call_deferred()


func _show_intro() -> void:
	if done:
		return
	get_tree().paused = true
	_menu.open(($Player as Player).get_head(), maxi(0, Progress.index_of(scene_file_path)), LevelMenu.Page.INTRO, brief())


func _process(delta: float) -> void:
	if done:
		return
	if GameState.run_over:
		fail("\n".join(["Your users gave up"] + GameState.cause()))
		return
	if timed:
		time_left = maxf(0.0, time_left - delta)
	_cost_clock += delta
	if _cost_clock > intro_time:
		_cost_spent += GameState.upkeep() * delta
	for goal in goals:
		goal.update(delta)
	if goals.all(func(g: Goal) -> bool: return g.done):
		complete()
		return
	if time_left <= 0.0:
		fail("\n".join(["Out of time"] + GameState.cause() + goals.filter(func(g: Goal) -> bool: return not g.done).map(func(g: Goal) -> String: return g.text)))
		return
	time_in_beat += delta
	if GameState.grace and time_in_beat >= SETTLE:
		GameState.grace = false
		GameState.forget()
	var over: bool = GameState.percentiles[99] > GameState.sla_targets[99]
	_p99_red_for = _p99_red_for + delta if over else 0.0
	p99_green_for = 0.0 if over else p99_green_for + delta
	p99_red = _p99_red_for >= red_delay
	_tick_events(delta)
	step(delta)


func begin() -> void:
	pass


func brief() -> String:
	return ""


func step(_delta: float) -> void:
	pass


func bought(_thing: Device) -> void:
	pass


## queues a timed traffic event with a countdown warning and start and finish callbacks
func announce(text: String, after: float, length: float, start: Callable, finish: Callable, info := {}) -> void:
	var event := {"text": text, "wait": after, "left": length, "start": start, "finish": finish}
	event.merge(info)
	events.append(event)


func next_event() -> String:
	if events.is_empty() or events[0].wait > WARN:
		return ""
	return "%s in %ds" % [events[0].text, ceili(events[0].wait)] if events[0].wait > 0.0 else "%s now" % events[0].text


func _tick_events(delta: float) -> void:
	if events.is_empty():
		return
	var event: Dictionary = events[0]
	if event.wait > 0.0:
		event.wait -= delta
		if event.wait <= 0.0:
			Sfx.play(&"beep")
			event.start.call()
	else:
		event.left -= delta
		if event.left <= 0.0:
			events.pop_front()
			event.finish.call()


func clock_text() -> String:
	return LevelMenu.clock(time_left)


func clock_color() -> Color:
	if not timed or time_left > 30.0:
		return Color.WHITE
	if time_left > 10.0:
		return PartVisuals.AMBER
	var period := 0.3 if time_left <= 5.0 else 0.6
	var lit := fmod(Time.get_ticks_msec() / 1000.0, period) < period * 0.5
	return PartVisuals.RED if lit else PartVisuals.AMBER


func survive_goal() -> Goal:
	return Goal.new("Survive %s" % LevelMenu.clock(survive_time), func() -> bool: return time_left <= 0.0)


func serve_goal(count: int) -> Goal:
	return Goal.new("Serve %d answers" % count, func() -> bool: return GameState.answered >= count, func() -> String: return "%d/%d" % [mini(GameState.answered, count), count])


func clean_goal(seconds: float, active := Callable()) -> Goal:
	var seen := [GameState.failed]
	var check := func() -> bool:
		var clean: bool = GameState.failed == seen[0]
		seen[0] = GameState.failed
		return clean and door.rate > 0.0 and (active.is_null() or active.call())
	return Goal.new("No drops for %ds" % seconds, check, Callable(), seconds)


func failure_goal(percent: int) -> Goal:
	return Goal.new("Under %d%% failed" % percent, func() -> bool: return GameState.failed * 100 < percent * maxi(1, GameState.answered + GameState.failed), func() -> String: return "%d%% now" % roundi(100.0 * GameState.failed / maxi(1, GameState.answered + GameState.failed)), 0.0, false)


func success_goal(percent: int) -> Goal:
	return Goal.new("%d%% request success" % percent, func() -> bool: return GameState.answered * 100 >= percent * maxi(1, GameState.answered + GameState.failed), func() -> String: return "%d%% now" % floori(GameState.answered_share() * 100.0), 0.0, false)


func average_cost() -> int:
	return roundi(_cost_spent / maxf(_cost_clock - intro_time, 1.0))


func cost_goal(limit: int) -> Goal:
	return Goal.new("Avg cost under %d/min" % limit, func() -> bool: return average_cost() <= limit, func() -> String: return "%d/min now" % average_cost(), 0.0, false)


func coins_goal(target: int) -> Goal:
	return Goal.new("Finish with %d coins" % target, func() -> bool: return GameState.coins >= target, func() -> String: return "%d/%d" % [GameState.coins, target], 0.0, false)


## returns the two metric bars shown on the wrist watch
func watch_metrics() -> Array[Dictionary]:
	return [
		watch_latency("AVG", GameState.average_latency, GameState.sla_targets[50]),
		watch_latency("99%", GameState.percentiles[99], GameState.sla_targets[99]),
	]


static func watch_latency(label: String, value: float, target: float) -> Dictionary:
	var ratio := value / maxf(target, 0.01)
	var color := PartVisuals.GREEN if ratio <= 0.75 else (PartVisuals.AMBER if ratio <= 1.0 else PartVisuals.RED)
	return {
		"label": label,
		"text": "FAIL" if is_inf(value) else ("%.2fs" % value if value < 1.0 else "%.1fs" % minf(value, 99.9)),
		"fill": minf(ratio / WatchView.BAR_TOP, 1.0),
		"tick": 1.0 / WatchView.BAR_TOP,
		"color": color,
		"urgent": value > target and GameState.happiness < GameState.HAPPY / 2.0,
	}


func watch_cost(limit: int) -> Dictionary:
	var cost := average_cost()
	var ratio := float(cost) / maxf(float(limit), 1.0)
	var color := PartVisuals.GREEN if ratio <= 0.85 else (PartVisuals.AMBER if ratio <= 1.0 else PartVisuals.RED)
	return {
		"label": "COST",
		"text": "%d" % cost,
		"fill": minf(ratio / WatchView.BAR_TOP, 1.0),
		"tick": 1.0 / WatchView.BAR_TOP,
		"color": color,
		"urgent": cost > limit,
	}


static func watch_coins(target: int) -> Dictionary:
	var ratio := float(GameState.coins) / maxf(float(target), 1.0)
	var color := PartVisuals.GREEN if ratio >= 1.0 else (PartVisuals.AMBER if ratio >= 0.6 else PartVisuals.RED)
	return {
		"label": "GOAL",
		"text": "%d" % target,
		"fill": clampf(ratio, 0.0, 1.0),
		"tick": 1.0,
		"color": color,
		"urgent": false,
	}


static func watch_success(percent: int) -> Dictionary:
	var share := GameState.answered_share() * 100.0
	var color := PartVisuals.GREEN if share >= percent else (PartVisuals.AMBER if share >= percent - 5.0 else PartVisuals.RED)
	return {
		"label": "OK",
		"text": "%d%%" % floori(share),
		"fill": clampf(share / 100.0, 0.0, 1.0),
		"tick": percent / 100.0,
		"color": color,
		"urgent": share < percent,
	}


static func watch_users() -> Dictionary:
	var pct := GameState.happiness / GameState.HAPPY * 100.0
	var color := PartVisuals.GREEN if pct >= 60.0 else (PartVisuals.AMBER if pct >= 30.0 else PartVisuals.RED)
	return {
		"label": "USER",
		"text": "%d%%" % roundi(pct),
		"fill": clampf(pct / 100.0, 0.0, 1.0),
		"tick": -1.0,
		"color": color,
		"urgent": pct < 50.0,
	}


static func watch_rate(value: float, target: float, peak: float) -> Dictionary:
	var top := maxf(peak * 1.2, 1.0)
	var color := PartVisuals.GREEN if value >= target else (PartVisuals.AMBER if value >= target * 0.7 else PartVisuals.RED)
	return {
		"label": "REQ",
		"text": "%.1f/s" % value,
		"fill": clampf(value / top, 0.0, 1.0),
		"tick": clampf(target / top, 0.0, 1.0),
		"color": color,
		"urgent": false,
	}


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
	Progress.finish(Progress.index_of(scene_file_path), GameState.stars())
	_end(LevelMenu.Page.WON, "\n".join(["%s of requests answered" % GameState.share_text(), GameState.star_hint()] + goals.map(func(g: Goal) -> String: return g.text)))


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
	var seen: Array[Node3D] = []
	var frontier: Array[Node3D] = []
	if is_instance_valid(door.source):
		frontier.append(door.source)
	while not frontier.is_empty():
		var node: Node3D = frontier.pop_front()
		if node in seen:
			continue
		seen.append(node)
		if node is Server and node.alive and node not in found:
			found.append(node)
		elif Wiring.fans_out(node):
			for d in node.downstream:
				if is_instance_valid(d):
					frontier.append(d)
	return found


func rewire() -> void:
	var lb := balancer()
	var db: Database = null
	for d in _devices():
		if d is Database:
			db = d
	if lb:
		door.source = lb
		for s in servers():
			lb.connect_to(s)
	for s in servers():
		if db and s.data_store() == null:
			s.connect_to(db)


func _on_purchased(_item: ShopItem, thing: Node3D) -> void:
	if not thing is Device:
		return
	thing.purchased = true
	var spot := Placeable.new()
	spot.on_wall = false
	spot.half_width = 0.35
	thing.add_child(spot)
	if thing is Server:
		thing.server_name = "Server %s" % char(64 + servers().size())
		thing.set_alive(false, "Starting")
		thing.boot()
	area.planner.scan()
	area.planner.settle(spot, store.global_transform * DROP_SPOT)
	wiring.attach(thing)
	thing.add_child(DevicePanel.new(thing))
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
