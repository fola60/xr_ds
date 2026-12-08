extends Node3D
## Level 1: one server, GET requests only.
## Teaches that a server has limited capacity: when requests arrive faster than it can
## process them, a queue forms and latency rises, and p99 shows it before p50.
## The fix taught is vertical scaling (a faster CPU); the level ends by showing that
## one machine has a ceiling, which sets up level 2 (more servers and a load balancer).

enum Beat { TOUR, WARM_UP, QUEUE, UPGRADE, CEILING, COMPLETE, FAILED }

const TOUR := [
	[^"PlayArea/Users/Jar", "Hi! This tube holds your last 100 requests, sorted fastest at the bottom to slowest at the top. The median ring must stay green, and so must the slowest 1% ring near the top."],
	[^"PlayArea/Users", "This door is where your requests will be arriving from. Their requests slide in along the floor as arrows, and the answers float back as balls."],
	[^"PlayArea/Server", "This is your server. Requests line up in front of it and get processed one by one. Look at it to see how busy it is."],
	[^"PlayArea/Store", "This is the store. Spend the coins you earn on faster parts, then drop them on the server. Sell what you don't need in the bin."],
]
const PROMPTS := {
	Beat.WARM_UP: "Here come the requests! Every answer that makes it back through the door earns coins.",
	Beat.QUEUE: "Traffic is rising. Look at the server to see its load, and watch the slowest 1% ring on the tube.",
	Beat.UPGRADE: "The slowest 1% ring is red: some requests wait in the queue, even though the median is still fast. Grab the faster CPU from the store and drop it on the server.",
	Beat.CEILING: "Faster CPU: each request takes half as long, so the queue drains. But traffic keeps growing...",
}

@export var tour_read_time := 3.0
@export var warm_up_rate := 0.5 ## Requests per second at the start.
@export var warm_up_time := 25.0
@export var queue_rate := 2.6 ## Just over what a base server handles (2.5/s).
@export var queue_ramp_time := 60.0
@export var ceiling_rate := 6.0 ## Past what the 2 GHz server handles (5/s).
@export var ceiling_ramp_time := 60.0
@export var ceiling_hold := 20.0 ## Seconds after hitting the ceiling before the level completes.
@export var p99_red_delay := 3.0 ## How long p99 must stay red before a beat reacts to it.

var beat := Beat.TOUR

var _time_in_beat := 0.0
var _p99_red_for := 0.0
var _starting_ghz := 0.0
var _ceiling_hit := false
var _prompt_text := ""
var _focus: Node3D
var _stop := -1

@onready var _spawner: UserDoor = $PlayArea/Users
@onready var _server: Server = $PlayArea/Server
@onready var _jar: Node3D = $PlayArea/Users/Jar
@onready var _guide: Guide = $PlayArea/Guide


func _ready() -> void:
	XRMode.apply_environment($WorldEnvironment.environment, [$Floor/MeshInstance3D])
	GameInput.quick_restart = false
	GameInput.restart_requested.connect(_restart)
	GameInput.menu_requested.connect(_toggle_pause)
	GameState.start_run()
	_starting_ghz = _server.cpu.clock_ghz
	_spawner.get_share = 1.0 # GET only in level 1.
	_spawner.rate = 0.0
	_next_stop()


func _process(delta: float) -> void:
	_show_prompt()
	if beat == Beat.COMPLETE or beat == Beat.FAILED:
		return
	if GameState.run_over:
		_enter(Beat.FAILED)
		return

	_time_in_beat += delta
	_p99_red_for = _p99_red_for + delta if GameState.percentiles[99] > GameState.sla_targets[99] else 0.0
	var p99_red := _p99_red_for >= p99_red_delay

	match beat:
		Beat.TOUR:
			if _guide.idle > tour_read_time:
				_next_stop()
		Beat.WARM_UP:
			if _time_in_beat >= warm_up_time:
				_enter(Beat.QUEUE)
		Beat.QUEUE:
			# Move on when p99 breaks, or after the ramp anyway in case traffic was kind.
			if p99_red or _time_in_beat >= queue_ramp_time + 20.0:
				_enter(Beat.UPGRADE)
		Beat.UPGRADE:
			if _server.cpu.clock_ghz > _starting_ghz:
				_enter(Beat.CEILING)
		Beat.CEILING:
			if not _ceiling_hit and _time_in_beat > 15.0 and (p99_red or _time_in_beat >= ceiling_ramp_time):
				_ceiling_hit = true
				_time_in_beat = 0.0
				_focus = _jar
				_prompt_text = "The slowest 1% is red again. Even the fastest CPU has a limit: one machine can only do so much. Next: more servers."
			elif _ceiling_hit and _time_in_beat >= ceiling_hold:
				_enter(Beat.COMPLETE)


func _next_stop() -> void:
	_stop += 1
	if _stop == TOUR.size():
		_enter(Beat.WARM_UP)
		return
	_focus = get_node(TOUR[_stop][0])
	_prompt_text = TOUR[_stop][1]


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene() # _ready calls GameState.start_run(), so stats reset.


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	_show_prompt()


func _show_prompt() -> void:
	var text := _prompt_text
	if get_tree().paused:
		text = "Paused. Press the menu button (Esc) to carry on, or hold B to restart."
	elif GameInput.restart_progress > 0.0:
		text = "Restarting %d%%" % int(GameInput.restart_progress * 100)
	_guide.say(text, null if get_tree().paused else _focus)


func _enter(next: Beat) -> void:
	beat = next
	_time_in_beat = 0.0
	if next in PROMPTS:
		_prompt_text = PROMPTS[next]
	_focus = {Beat.WARM_UP: _server, Beat.QUEUE: _jar, Beat.UPGRADE: $PlayArea/Store, Beat.CEILING: _server}.get(next)
	match next:
		Beat.QUEUE:
			_spawner.ramp_to(queue_rate, queue_ramp_time)
		Beat.WARM_UP:
			_spawner.rate = warm_up_rate
		Beat.UPGRADE:
			_spawner.ramp_to(_spawner.rate, 0.01) # Hold traffic steady until the player upgrades.
		Beat.CEILING:
			_spawner.ramp_to(ceiling_rate, ceiling_ramp_time)
		Beat.COMPLETE:
			_spawner.ramp_to(0.0, 0.01)
			GameInput.quick_restart = true
			_prompt_text = "Level complete! Coins: %d. Press B (R) to play again." % GameState.coins
		Beat.FAILED:
			_spawner.ramp_to(0.0, 0.01)
			GameInput.quick_restart = true
			_prompt_text = "Run over: the median stayed red for 30 seconds, so half your requests were too slow. Press B (R) to try again."
