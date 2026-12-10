extends Level

@export var rate := 2.0
@export var calm_time := 20.0
@export var crash_every := 25.0
@export var downtime := 12.0

var _next_crash := 0.0
var _crashed: Server
var _down_left := 0.0


func begin() -> void:
	door.get_share = 1.0
	new_beat()
	_next_crash = intro_time + calm_time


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
		_next_crash += 5.0
		return
	_crashed = targets.pick_random()
	_crashed.set_alive(false, "Hardware failure")
	_down_left = downtime
	_next_crash = time_in_beat + downtime + crash_every

