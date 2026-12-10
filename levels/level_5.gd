extends Level

enum Beat { INTRO, CALM, GROW, CACHED }

@export var get_share := 0.9
@export var key_skew := 3.0
@export var calm_rate := 5.0
@export var calm_time := 25.0
@export var grow_rate := 11.0
@export var grow_ramp := 40.0

var beat := Beat.INTRO



func begin() -> void:
	door.get_share = get_share
	door.key_skew = key_skew
	_enter(Beat.INTRO)


func step(delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.GROW)
		Beat.GROW:
			if _cached():
				_enter(Beat.CACHED)


func _cached() -> bool:
	var all := served()
	for s in all:
		var store := s.data_store()
		if not (store is Cache and (store as Cache).database()):
			return false
	return not all.is_empty()


func _enter(next: Beat) -> void:
	beat = next
	new_beat(next == Beat.GROW or next == Beat.CACHED)
	match next:
		Beat.CALM:
			door.rate = calm_rate
		Beat.GROW:
			door.ramp_to(grow_rate, grow_ramp)
