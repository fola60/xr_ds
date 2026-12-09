extends Level

enum Beat { INTRO, CALM, BUSY, OVERLOAD, DRAIN, CEILING }

@export var calm_rate := 1.0
@export var calm_time := 30.0
@export var busy_rate := 2.2
@export var busy_ramp := 60.0
@export var overload_rate := 2.9
@export var overload_ramp := 30.0
@export var drain_time := 20.0
@export var ceiling_rate := 6.0
@export var ceiling_ramp := 60.0

var beat := Beat.INTRO

var _starting_ghz := 0.0
var _boosted := false

@onready var _server: Server = $PlayArea/Server


func begin() -> void:
	_starting_ghz = _server.cpu.clock_ghz
	door.get_share = 1.0
	_enter(Beat.INTRO)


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
			if _server.cpu.clock_ghz > _starting_ghz:
				_enter(Beat.DRAIN)
		Beat.DRAIN:
			if time_in_beat >= drain_time:
				_enter(Beat.CEILING)
		Beat.CEILING:
			if p99_red and door.rate > 0.85 * _server.capacity() or time_in_beat >= ceiling_ramp:
				complete()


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
