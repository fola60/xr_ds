extends Level

enum Beat { INTRO, CALM, SPIKE }

@export var calm_rate := 7.0
@export var calm_time := 20.0
@export var spike_rate := 16.0
@export var spike_time := 30.0

var beat := Beat.INTRO


func begin() -> void:
	door.get_share = 1.0
	door.retries = true
	_enter(Beat.INTRO)


func step(_delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.SPIKE)
		Beat.SPIKE:
			if time_in_beat >= spike_time:
				_enter(Beat.CALM)


func _enter(next: Beat) -> void:
	beat = next
	new_beat(true)
	match next:
		Beat.CALM:
			door.rate = calm_rate
		Beat.SPIKE:
			door.rate = spike_rate
