extends Level

enum Beat { INTRO, CALM, SURGE, BALANCE }

@export var calm_rate := 2.5
@export var calm_time := 30.0
@export var surge_rate := 6.0
@export var surge_ramp := 40.0
@export var peak_time := 30.0

var beat := Beat.INTRO



func begin() -> void:
	door.get_share = 1.0
	_enter(Beat.INTRO)


func step(_delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.SURGE)
		Beat.SURGE:
			if door.source is LoadBalancer and served().size() >= 2:
				_enter(Beat.BALANCE)


func _enter(next: Beat) -> void:
	beat = next
	new_beat(next == Beat.BALANCE)
	match next:
		Beat.CALM:
			door.rate = calm_rate
		Beat.SURGE:
			door.ramp_to(surge_rate, surge_ramp)
