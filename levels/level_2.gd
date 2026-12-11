extends Level
## Level 2 (Balancing): teaches horizontal scaling with a 7.5 req/s surge beyond one 2-core server.

enum Beat { INTRO, CALM, SURGE }

@export var calm_rate := 2.5
@export var calm_time := 10.0
@export var surge_rate := 7.5
@export var surge_ramp := 10.0
@export var target_rate := 6.8
@export var rate_window := 6.0
@export var hold_time := 15.0
@export var answer_within := 5.0

var beat := Beat.INTRO


func brief() -> String:
	return "Traffic will surge to 7.5 requests/sec - more than one 2-core server can handle alone.\nKeep up while holding average latency under 0.58s for 15s."


func begin() -> void:
	door.get_share = 1.0
	var in_surge := func() -> bool: return beat == Beat.SURGE and time_in_beat >= surge_ramp
	var rate_ok := func() -> bool: return in_surge.call() and throughput() >= target_rate
	var p50_ok := func() -> bool: return in_surge.call() and not GameState.recent.is_empty() and GameState.percentiles[50] <= p50_target
	var rate_text := func() -> String: return "%.1f/s" % throughput() if in_surge.call() else "Waiting for surge"
	var p50_text := func() -> String: return "%.2fs" % GameState.percentiles[50] if in_surge.call() else "Waiting for surge"
	goals = [
		Goal.new("Handle %.1f req/s" % surge_rate, rate_ok, rate_text, hold_time),
		Goal.new("Average latency under %.2fs" % p50_target, p50_ok, p50_text, hold_time),
		survive_goal(),
	]
	_enter(Beat.INTRO)


func watch_metrics() -> Array[Dictionary]:
	return [
		watch_rate(throughput(), target_rate, surge_rate),
		watch_latency("AVG", GameState.percentiles[50], p50_target),
	]


func step(_delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.SURGE)


func throughput() -> float:
	var handled := 0
	var finished := 0
	for r in GameState.recent:
		if r.x >= GameState.clock - rate_window:
			finished += 1
			handled += int(r.y <= answer_within)
	return door.rate * handled / finished if finished > 0 else 0.0


func _enter(next: Beat) -> void:
	beat = next
	new_beat()
	match next:
		Beat.CALM:
			door.rate = calm_rate
		Beat.SURGE:
			door.ramp_to(surge_rate, surge_ramp)
