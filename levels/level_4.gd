extends Level

@export var low_rate := 1.5
@export var high_rate := 10.0
@export var wave_time := 60.0
@export var waves := 3
@export var upkeep := 15.0
@export var goal := 4800

var _owed := 0.0


func begin() -> void:
	door.get_share = 1.0
	new_beat()
	for s in servers():
		s.server_name += "\n%d coins/s" % upkeep


func step(delta: float) -> void:
	if time_in_beat < intro_time:
		return
	var t := time_in_beat - intro_time
	door.rate = lerpf(low_rate, high_rate, 0.5 - 0.5 * cos(TAU * t / wave_time))
	_owed += delta * upkeep * servers().filter(func(s: Server) -> bool: return s.alive).size()
	GameState.coins -= int(_owed)
	_owed -= int(_owed)
	if GameState.coins < 0:
		fail("Out of coins")


func goal_met() -> bool:
	return GameState.coins >= goal


func goal_text() -> String:
	return "Needed %d coins" % goal
