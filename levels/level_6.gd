extends Level
## Level 6 (Auto scaling): teaches elastic capacity on a 1..16 req/s cosine wave under an average upkeep budget.

@export var low_rate := 1.0
@export var peak_rate := 16.0
@export var wave_time := 115.0
@export var peakiness := 2.0
@export var coin_goal := 500
@export var fail_percent := 5

var _clock := 0.0


func brief() -> String:
	return "Traffic rises and falls in big waves up to 16/s. Leaving all 4 servers on drains your coins; too few drops requests at the peak.\nUse Auto scaling to keep 95% success and finish with %d coins." % coin_goal


func begin() -> void:
	door.get_share = 1.0
	var lb := balancer()
	if lb and not lb.servers().is_empty():
		lb.set_threshold_pct(lb.servers()[0], 0)
	goals = [success_goal(100 - fail_percent), coins_goal(coin_goal), survive_goal()]
	new_beat()


func watch_metrics() -> Array[Dictionary]:
	return [
		watch_success(100 - fail_percent),
		watch_coins(coin_goal),
	]


func step(delta: float) -> void:
	_clock += delta
	var t := _clock - intro_time
	door.rate = 0.0 if t < 0.0 else lerpf(low_rate, peak_rate, pow(0.5 - 0.5 * cos(TAU * t / wave_time), peakiness))
