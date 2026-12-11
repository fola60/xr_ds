class_name LoadBalancer
extends Device
## Forwards each arriving request to one of its downstream devices.
## With nothing connected, requests are dropped.

enum Strategy { ROUND_ROBIN, LEAST_CONNECTIONS }
const STRATEGY_NAMES: Array[String] = ["Round robin", "Least connections"]
const MODE_NAMES: Array[String] = ["Manual", "Auto"]
const OFF_AFTER := 4.0 ## Seconds traffic must stay quiet before an extra server is switched off.
const RATE_WINDOW := 5.0
const STEP := 10
const MIN_PCT := 30
const MAX_PCT := 90
const DEFAULT_PCT := 50
const HYSTERESIS := 15

@export var strategy := Strategy.ROUND_ROBIN
@export var auto := false

var traffic := 0.0 ## Requests per second arriving lately.
var last_action := ""

var forwarded := 0
var dropped := 0

var _next := 0 ## Round robin position.
var _arrivals: Array[float] = []
var _thresholds := {} ## Server -> int percent (0 = Always, 30..90 = start above load %).
var _quiet := 0.0 ## Seconds traffic has been low enough to scale down.


func _process(delta: float) -> void:
	while not _arrivals.is_empty() and _arrivals[0] < GameState.clock - RATE_WINDOW:
		_arrivals.pop_front()
	traffic = _arrivals.size() / RATE_WINDOW
	if not auto:
		_quiet = 0.0
		return
	var srvs := servers()
	if srvs.is_empty():
		return
	# Ensure Always-on servers (0%) stay running.
	for s in srvs:
		if threshold_pct(s) == 0:
			if s.draining:
				s.draining = false
			elif not s.alive and not s.starting() and not s.broken:
				s.boot()
	# Scale up if any stopped/draining server's load % threshold is exceeded.
	var active_cap := active_capacity()
	var next := _next_to_start(srvs, active_cap)
	if next:
		_quiet = 0.0
		if next.draining:
			next.draining = false
		else:
			next.boot()
		last_action = "Started %s at %d%%" % [next.short_name(), load_pct()]
		return
	# Scale down if removing the highest-threshold extra server still leaves headroom.
	var spare := _next_to_stop(srvs)
	if spare == null:
		_quiet = 0.0
		return
	var cap_without := running_capacity() - spare.capacity()
	var down_pct := maxf(10.0, float(threshold_pct(spare) - HYSTERESIS))
	if cap_without > 0.0 and traffic <= cap_without * (down_pct / 100.0):
		_quiet += delta
		if _quiet >= OFF_AFTER:
			_quiet = 0.0
			spare.drain()
			last_action = "Stopped %s at %d%%" % [spare.short_name(), load_pct()]
	else:
		_quiet = 0.0


func threshold_pct(server: Server) -> int:
	return int(_thresholds.get(server, DEFAULT_PCT))


func set_threshold_pct(server: Server, pct: int) -> void:
	_thresholds[server] = 0 if pct <= 0 else clampi(pct, MIN_PCT, MAX_PCT)


func step_threshold_pct(server: Server, up: bool) -> void:
	var cur := threshold_pct(server)
	if up:
		set_threshold_pct(server, MIN_PCT if cur == 0 else cur + STEP)
	else:
		set_threshold_pct(server, 0 if cur <= MIN_PCT else cur - STEP)


func load_pct() -> int:
	var cap := running_capacity()
	return roundi(100.0 * traffic / cap) if cap > 0.0 else (100 if traffic > 0.0 else 0)


## Seconds until the next extra server scales down, or -1.
func off_in(server: Server) -> float:
	if not auto or _quiet <= 0.0:
		return -1.0
	return OFF_AFTER - _quiet if server == _next_to_stop(servers()) else -1.0


func running_capacity() -> float:
	return servers().filter(func(s: Server) -> bool: return s.alive and not s.draining).reduce(func(total: float, s: Server) -> float: return total + s.capacity(), 0.0)


func active_capacity() -> float:
	return servers().filter(func(s: Server) -> bool: return (s.alive and not s.draining) or s.starting()).reduce(func(total: float, s: Server) -> float: return total + s.capacity(), 0.0)


func _next_to_start(srvs: Array[Server], active_cap: float) -> Server:
	var best: Server = null
	var best_pct := 999
	for s in srvs:
		if s.broken or (s.alive and not s.draining) or s.starting():
			continue
		var pct := threshold_pct(s)
		if pct <= 0:
			continue
		if active_cap > 0.0 and traffic < active_cap * (pct / 100.0):
			continue
		if best == null or pct < best_pct or (pct == best_pct and s.draining and not best.draining):
			best = s
			best_pct = pct
	return best


func _next_to_stop(srvs: Array[Server]) -> Server:
	var running := srvs.filter(func(s: Server) -> bool: return s.alive and not s.draining)
	if running.size() <= 1:
		return null
	var best: Server = null
	var best_pct := -1
	for i in range(running.size() - 1, -1, -1):
		var s: Server = running[i]
		var pct := threshold_pct(s)
		if pct > 0 and pct > best_pct:
			best = s
			best_pct = pct
	return best


func servers() -> Array[Server]:
	var found: Array[Server] = []
	for d in downstream:
		if is_instance_valid(d) and d is Server:
			found.append(d)
	return found


func has_room() -> bool:
	for d in downstream:
		if is_instance_valid(d) and d.has_method("has_room") and d.has_room():
			return true
	return false


func current_load() -> int:
	var total := 0
	for d in downstream:
		if is_instance_valid(d) and d.has_method("current_load"):
			total += d.current_load()
	return total


func switch(server: Server) -> void:
	if server.broken:
		return
	if server.alive and not server.draining:
		server.drain()
	else:
		server.boot()


func receive(request: Request) -> void:
	in_flight -= 1
	_arrivals.append(GameState.clock)
	var to := _pick()
	if to == null:
		dropped += 1
		request_dropped.emit(self, request.payload)
		request.queue_free()
	else:
		forwarded += 1
		send(request, to)


func drop_alert() -> String:
	return "No servers"


func drop_cause() -> Array:
	for d in downstream:
		if d is Server and not d.alive:
			return d.drop_cause()
	return ["%s had no servers to send to" % short_name(), "Connect servers to the load balancer."]


func display_name() -> String:
	return "Load Balancer"


func upkeep() -> int:
	return 60


func panel_settings() -> Array[DeviceSetting]:
	return [DeviceSetting.choice([&"round_robin", &"least_connections"], func() -> int: return strategy, func(i: int) -> void: strategy = i as Strategy, STRATEGY_NAMES)]


func mode_setting() -> DeviceSetting:
	return DeviceSetting.choice([&"manual", &"auto"], func() -> int: return int(auto), func(i: int) -> void: auto = i == 1, MODE_NAMES)


func help_text() -> String:
	return "Spreads incoming traffic across connected servers. Round Robin takes turns; Least Connections picks the least busy server. Tap a server dot to turn it on or off."


func auto_help_text() -> String:
	return "Set an Add above % limit for each server. When load passes that limit, that server boots; when traffic stays quiet, it shuts down. Set to Always to keep a server on."


func _pick() -> Device:
	# Skip empty or deleted entries
	var targets: Array[Device] = []
	for d in downstream:
		if is_instance_valid(d) and not (d is Server and (not d.alive or d.draining)):
			targets.append(d)
	if targets.is_empty():
		return null
	match strategy:
		Strategy.LEAST_CONNECTIONS:
			var best: Device = targets[0]
			for d in targets:
				if _load_of(d) < _load_of(best):
					best = d
			return best
		_:
			_next %= targets.size()
			var d := targets[_next]
			_next += 1
			return d


## How busy a downstream device is.
func _load_of(d: Device) -> int:
	return d.current_load() if d.has_method("current_load") else 0
