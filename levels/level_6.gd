extends Level
## Level 6 (Auto scaling): teaches elastic capacity on a 1..16 req/s cosine wave under an average upkeep budget.

@export var low_rate := 1.0
@export var peak_rate := 16.0
@export var wave_time := 120.0
@export var peakiness := 2.0
@export var cost_limit := 670
@export var fail_percent := 5

var _clock := 0.0


func brief() -> String:
	return "Traffic rises and falls in big waves up to 16/s. Leaving all 4 servers on costs too much; too few drops requests at the peak.\nUse Auto scaling to keep cost under 670/min and failures under 5%."


func begin() -> void:
	door.get_share = 1.0
	goals = [success_goal(100 - fail_percent), cost_goal(cost_limit), survive_goal()]
	new_beat()


func watch_metrics() -> Array[Dictionary]:
	return [
		watch_success(100 - fail_percent),
		watch_cost(cost_limit),
	]


func step(delta: float) -> void:
	_clock += delta
	var t := _clock - intro_time
	door.rate = 0.0 if t < 0.0 else lerpf(low_rate, peak_rate, pow(0.5 - 0.5 * cos(TAU * t / wave_time), peakiness))
