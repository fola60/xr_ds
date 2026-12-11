extends Level
## Level 3 (Spikes): teaches buffering short 18 req/s flash sales with a Message Queue within a tight cost budget.

enum Beat { INTRO, CALM, SALES }

@export var calm_rate := 2.0
@export var calm_time := 5.0
@export var sale_rate := 18.0
@export var sale_lengths: Array[float] = [2.0, 2.0, 2.0]
@export var sale_gap := 20.0
@export var clean_time := 50.0
@export var coin_goal := 250
@export var fail_percent := 5

var beat := Beat.INTRO


func brief() -> String:
	return "Announced flash sales will hit 9x normal traffic in 2-second bursts.\nAbsorb the bursts with 95% success and finish with %d coins." % coin_goal


func begin() -> void:
	door.get_share = 1.0
	goals = [success_goal(100 - fail_percent), coins_goal(coin_goal), survive_goal()]
	_enter(Beat.INTRO)


func watch_metrics() -> Array[Dictionary]:
	return [
		watch_success(100 - fail_percent),
		watch_coins(coin_goal),
	]


func step(_delta: float) -> void:
	if beat == Beat.INTRO and time_in_beat >= intro_time:
		_enter(Beat.CALM)


func _enter(next: Beat) -> void:
	beat = next
	new_beat()
	if next == Beat.CALM:
		door.rate = calm_rate
		for i in sale_lengths.size():
			announce("Flash sale", calm_time + WARN if i == 0 else sale_gap, sale_lengths[i], _sale.bind(sale_rate), _sale.bind(calm_rate), {"rate": sale_rate})


func _sale(rate: float) -> void:
	door.rate = rate
	beat = Beat.SALES
