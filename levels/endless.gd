class_name Endless
extends Level
## endless survival mode cycling through growth flash sale write rush hot keys outage and mixed waves

enum Kind { GROWTH, SALE, WRITES, HOT, OUTAGE, MIXED }

const WAVES: Array[Dictionary] = [
	{"kind": Kind.GROWTH, "name": "Growth", "detail": "More users keep joining"},
	{"kind": Kind.SALE, "name": "Flash sale", "detail": "Short bursts · 8s apart"},
	{"kind": Kind.WRITES, "name": "Write rush", "detail": "Mostly writes"},
	{"kind": Kind.HOT, "name": "Hot keys", "detail": "Most requests ask for the same few users"},
	{"kind": Kind.OUTAGE, "name": "Outage", "detail": "A server goes down"},
	{"kind": Kind.MIXED, "name": "Mixed", "detail": "Bursts · writes · a server fails"},
]
const BURST_EVERY := 8.0
const BURST_TIME := 3.0

@export var start_rate := 1.5
@export var calm_time := 38.0
@export var min_calm := 26.0
@export var ramp := 0.25
@export var drift := 1.04
@export var growth := 0.9
@export var burst := 6.5
@export var downtime := 12.0
@export var skew := 2.0

var wave := 0
var active := false
var survived := 0.0
var best := 0.0
var best_wave := 0
var base := 0.0

var _kind := Kind.GROWTH
var _t := 0.0
var _writes := false
var _knock_at := INF
var _knock_count := 0
var _down: Array[Server] = []
var _down_left := 0.0


func brief() -> String:
	return "Survive endless waves of growth, flash sales, write rushes, hot keys, and server outages.\nBuild, wire, and scale your data centre to beat your best time."


func begin() -> void:
	door.get_share = 1.0
	door.key_skew = skew
	best = Progress.best_time()
	best_wave = Progress.best_wave()
	base = start_rate
	new_beat()
	_queue(intro_time + calm_time)


func step(delta: float) -> void:
	survived += delta
	_t += delta
	door.rate = 0.0 if survived < intro_time else _rate()
	if active and _t >= _knock_at:
		_knock_at = INF
		_knock()
	if not _down.is_empty():
		_down_left -= delta
		if _down_left <= 0.0:
			_revive()


func clock_text() -> String:
	return LevelMenu.clock(survived)


func wave_name() -> String:
	return WAVES[maxi(wave - 1, 0) % WAVES.size()].name


func cycle(number := wave) -> int:
	return maxi(number - 1, 0) / WAVES.size()


func fail(_reason := "") -> void:
	var record := "new best" if survived > best else "best %s" % LevelMenu.clock(best)
	Progress.record_endless(survived, wave)
	super("\n".join(["Survived %s · wave %d · %s" % [LevelMenu.clock(survived), wave, record]] + GameState.cause()))


func _hard(number := wave) -> float:
	return 1.0 + ramp * cycle(number)


func _queue(after: float) -> void:
	var next: Dictionary = WAVES[wave % WAVES.size()]
	var number := wave + 1
	var info := {"detail": next.detail}
	match next.kind:
		Kind.OUTAGE:
			info.merge({"heading": "Server outage", "live": _down_text})
		Kind.SALE:
			info.merge({"rate": _peak(next.kind, number), "lasts": BURST_TIME})
		_:
			info["rate"] = _peak(next.kind, number)
	announce(next.name, after, _length(next.kind, number), _start.bind(next.kind), _finish, info)


func _peak(kind: Kind, number: int) -> float:
	var h := _hard(number)
	match kind:
		Kind.GROWTH:
			return base + growth * h
		Kind.SALE:
			return base + burst * h
		Kind.WRITES:
			return base * 1.2
		Kind.HOT:
			return base * 1.3 + 1.5 * h
		Kind.MIXED:
			return base * 1.3 + burst * 0.7 * h
	return base


func _length(kind: Kind, number: int) -> float:
	var stretch := 1.0 + 0.15 * cycle(number)
	match kind:
		Kind.SALE:
			return (3 + cycle(number)) * BURST_EVERY
		Kind.OUTAGE:
			return _downtime(number) + 10.0
		Kind.MIXED:
			return 40.0 * stretch
	return 30.0 * stretch


func _downtime(number := wave) -> float:
	return downtime + 3.0 * cycle(number)


func _start(kind: Kind) -> void:
	wave += 1
	active = true
	_kind = kind
	_t = 0.0
	_knock_count = 1 + cycle() / 2
	match kind:
		Kind.WRITES:
			door.get_share = 0.4
		Kind.HOT:
			door.get_share = 0.97
			door.key_skew = 4.0
		Kind.OUTAGE:
			_knock_at = 3.0
		Kind.MIXED:
			door.get_share = 0.7
			door.key_skew = 3.0
			_knock_at = _length(kind, wave) / 2.0


func _finish() -> void:
	active = false
	_knock_at = INF
	_revive()
	base = _peak(_kind, wave) if _kind == Kind.GROWTH else base * drift
	_writes = _writes or _kind == Kind.WRITES
	door.get_share = 0.9 if _writes else 1.0
	door.key_skew = skew
	_queue(maxf(min_calm, calm_time - 2.0 * cycle(wave + 1)))


## computes the current arrival rate based on the active wave and burst cycle
func _rate() -> float:
	if not active:
		return base
	var peak := _peak(_kind, wave)
	var bursting := fmod(_t, BURST_EVERY) < BURST_TIME
	match _kind:
		Kind.GROWTH:
			return lerpf(base, peak, minf(1.0, _t / 25.0))
		Kind.SALE:
			return peak if bursting else base
		Kind.MIXED:
			return peak if bursting else base * 1.3
	return peak


func _knock() -> void:
	var targets := served()
	targets.shuffle()
	for s in targets.slice(0, mini(_knock_count, maxi(1, targets.size() - 1))):
		s.crash("Hardware failure", _downtime())
		_down.append(s)
	_down_left = _downtime()


func _down_text() -> String:
	var names := _down.filter(func(s: Server) -> bool: return is_instance_valid(s)).map(func(s: Server) -> String: return s.short_name())
	if names.is_empty():
		return "Servers back up" if _knock_at == INF else "A server goes down"
	return "%s %s down" % [" · ".join(names), "is" if names.size() == 1 else "are"]


func _revive() -> void:
	for s in _down:
		if is_instance_valid(s):
			s.set_alive(true)
	_down.clear()
