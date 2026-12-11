extends Level
## Level 4 (Caching): teaches caching and Little's law using skewed heavy GETs that pile up in server RAM behind a slow DB.

enum Beat { INTRO, CALM, RUSH }

@export var get_share := 0.9
@export var key_skew := 4.0
@export var request_mb := 250.0
@export var calm_rate := 2.0
@export var calm_time := 12.0
@export var rush_rate := 4.0
@export var rush_ramp := 12.0
@export var fast_time := 20.0

var beat := Beat.INTRO


func brief() -> String:
	return "Requests are heavy and most ask for the same popular users. A slow database makes requests pile up in server memory.\nGet average latency under 0.7s for 20s."


func begin() -> void:
	door.get_share = get_share
	door.key_skew = key_skew
	door.request_mb = request_mb
	door.needs_data = true
	var in_rush := func() -> bool: return beat == Beat.RUSH and time_in_beat >= rush_ramp
	var fast := func() -> bool: return in_rush.call() and not GameState.recent.is_empty() and GameState.percentiles[50] <= p50_target
	var shown := func() -> String: return "%.2fs" % GameState.percentiles[50] if in_rush.call() else "Waiting for rush"
	goals = [Goal.new("Average latency under %.1fs" % p50_target, fast, shown, fast_time), survive_goal()]
	_enter(Beat.INTRO)


func watch_metrics() -> Array[Dictionary]:
	return [
		watch_latency("AVG", GameState.percentiles[50], p50_target),
		watch_latency("99%", GameState.percentiles[99], GameState.sla_targets[99]),
	]


func step(_delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.RUSH)


func _enter(next: Beat) -> void:
	beat = next
	new_beat()
	match next:
		Beat.CALM:
			door.rate = calm_rate
		Beat.RUSH:
			door.ramp_to(rush_rate, rush_ramp)
