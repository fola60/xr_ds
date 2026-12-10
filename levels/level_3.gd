extends Level

enum Beat { INTRO, CALM, GROW, SHARED, BOTTLENECK }

@export var get_share := 0.7
@export var calm_rate := 3.0
@export var calm_time := 25.0
@export var grow_rate := 6.0
@export var grow_ramp := 30.0
@export var shared_rate := 8.0
@export var shared_ramp := 40.0
@export var read_time := 0.2
@export var write_time := 0.4

var beat := Beat.INTRO



func begin() -> void:
	door.get_share = get_share
	_enter(Beat.INTRO)


func bought(thing: Device) -> void:
	if thing is Database:
		thing.read_time = read_time
		thing.write_time = write_time


func step(delta: float) -> void:
	match beat:
		Beat.INTRO:
			if time_in_beat >= intro_time:
				_enter(Beat.CALM)
		Beat.CALM:
			if time_in_beat >= calm_time:
				_enter(Beat.GROW)
		Beat.GROW:
			if _shared():
				_enter(Beat.SHARED)
		Beat.SHARED:
			if served().size() >= 3 and _shared():
				_enter(Beat.BOTTLENECK)


func _shared(big := false) -> bool:
	var all := served()
	if all.is_empty():
		return false
	var db := all[0].database()
	for s in all:
		if s.database() == null or s.database() != db:
			return false
	return not big or db.connections > 2


func _enter(next: Beat) -> void:
	beat = next
	new_beat(next == Beat.SHARED or next == Beat.BOTTLENECK)
	match next:
		Beat.CALM:
			door.rate = calm_rate
		Beat.GROW:
			door.ramp_to(grow_rate, grow_ramp)
		Beat.SHARED:
			door.ramp_to(shared_rate, shared_ramp)
