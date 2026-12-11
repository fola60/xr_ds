extends Level
## Level 1 (Scale up): teaches vertical scaling by ramping traffic until a 1-core server overloads.

enum Beat { INTRO, CALM, BUSY, OVERLOAD, DRAIN, CEILING }

@export var calm_rate := 1.8
@export var calm_time := 6.0
@export var busy_rate := 3.2
@export var busy_ramp := 15.0
@export var overload_rate := 3.6
@export var overload_ramp := 15.0
@export var drain_time := 10.0
@export var ceiling_rate := 4.5
@export var ceiling_ramp := 25.0
@export var fast_time := 8.0

var beat := Beat.INTRO
var _boosted := false


func brief() -> String:
	return "Traffic is picking up, and your server is getting overloaded.\nUpgrade your server to keep median latency under 0.50s and survive 1:15."


func begin() -> void:
	door.get_share = 1.0
	goals = [Goal.new("Median under %.2fs" % p50_target, _fast, Callable(), fast_time), survive_goal()]
	_enter(Beat.INTRO)


func watch_metrics() -> Array[Dictionary]:
	return [
		watch_latency("MED", GameState.percentiles[50], p50_target),
		watch_latency("99%", GameState.percentiles[99], GameState.sla_targets[99]),
	]


func step(_delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.BUSY)
		Beat.BUSY:
			if p99_red:
				_enter(Beat.OVERLOAD)
			elif time_in_beat > busy_ramp + 30.0 and not _boosted:
				_boosted = true
				door.ramp_to(busy_rate * 1.15, 20.0)
		Beat.OVERLOAD:
			if _fast():
				_enter(Beat.DRAIN)
		Beat.DRAIN:
			if time_in_beat >= drain_time:
				_enter(Beat.CEILING)


func _fast() -> bool:
	return (beat > Beat.BUSY or (beat == Beat.BUSY and time_in_beat >= 10.0)) and not GameState.recent.is_empty() and GameState.percentiles[50] <= p50_target


func _enter(next: Beat) -> void:
	beat = next
	new_beat(next == Beat.DRAIN)
	match next:
		Beat.CALM:
			door.rate = calm_rate
		Beat.BUSY:
			door.ramp_to(busy_rate, busy_ramp)
		Beat.OVERLOAD:
			door.ramp_to(overload_rate, overload_ramp)
		Beat.CEILING:
			door.ramp_to(ceiling_rate, ceiling_ramp)
