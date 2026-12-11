extends Level
## Level 5 (Replicas): teaches redundancy and shared state by crashing a random server every 25s for 12s.

@export var rate := 2.5
@export var get_share := 0.7
@export var calm_time := 20.0
@export var crash_every := 25.0
@export var downtime := 12.0

var _next_crash := 0.0
var _crashed: Server
var _down_left := 0.0


func brief() -> String:
	return "Users read and write shared data, and hardware fails every 25 seconds for 12 seconds.\nKeep failures under 10% without losing user data."


func begin() -> void:
	door.get_share = get_share
	door.needs_data = true
	goals = [success_goal(90), survive_goal()]
	new_beat()
	_next_crash = intro_time + calm_time


func watch_metrics() -> Array[Dictionary]:
	return [
		watch_success(90),
		watch_users(),
	]


func step(delta: float) -> void:
	if time_in_beat >= intro_time and door.rate == 0.0:
		door.rate = rate
	if _crashed:
		_down_left -= delta
		if _down_left <= 0.0 or not is_instance_valid(_crashed):
			if is_instance_valid(_crashed):
				_crashed.set_alive(true)
			_crashed = null
		return
	if time_in_beat < _next_crash:
		return
	var targets := served()
	if targets.is_empty():
		targets = servers().filter(func(s: Server) -> bool: return s.alive)
	if targets.is_empty():
		_next_crash += 5.0
		return
	_crashed = targets.pick_random()
	_crashed.crash("Hardware failure", downtime)
	_down_left = downtime
	_next_crash = time_in_beat + downtime + crash_every
