extends Level

enum Beat { INTRO, CALM, SPIKE, AFTER }

@export var calm_rate := 6.0
@export var calm_time := 20.0
@export var spike_rate := 11.0
@export var spike_time := 15.0

var beat := Beat.INTRO



func begin() -> void:
	door.get_share = 1.0
	door.retries = true
	_enter(Beat.INTRO)


func bought(thing: Device) -> void:
	if thing is Gateway:
		thing.show_limit = false


func step(delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.SPIKE)
		Beat.SPIKE:
			if time_in_beat >= spike_time:
				_enter(Beat.AFTER)


func _enter(next: Beat) -> void:
	beat = next
	new_beat(next == Beat.SPIKE or next == Beat.AFTER)
	match next:
		Beat.CALM, Beat.AFTER:
			door.rate = calm_rate
		Beat.SPIKE:
			door.rate = spike_rate
