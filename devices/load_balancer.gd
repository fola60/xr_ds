class_name LoadBalancer
extends Device
## Forwards each arriving request to one of its downstream devices.
## With nothing connected, requests are dropped.

enum Strategy { ROUND_ROBIN, LEAST_CONNECTIONS }
const STRATEGY_NAMES: Array[String] = ["Round robin", "Least connections"]
const MODE_NAMES: Array[String] = ["Manual", "Auto"]
const OFF_AFTER := 10.0 ## Seconds traffic must stay under a server's threshold before it is switched off.
const RATE_WINDOW := 5.0
const STEP := 1.0
const MAX_THRESHOLD := 30.0

@export var strategy := Strategy.ROUND_ROBIN
@export var auto := false

var traffic := 0.0 ## Requests per second arriving lately.
var last_action := ""

var forwarded := 0
var dropped := 0

var _next := 0 ## Round robin position.
var _arrivals: Array[float] = []
var _thresholds := {} ## Server -> requests per second it turns on above; 0 keeps it always on.
var _below := {} ## Server -> seconds traffic has been under its threshold.


func _process(delta: float) -> void:
	while not _arrivals.is_empty() and _arrivals[0] < GameState.clock - RATE_WINDOW:
		_arrivals.pop_front()
	traffic = _arrivals.size() / RATE_WINDOW
	if not auto:
		_below.clear()
		return
	for s in servers():
		var limit := threshold(s)
		if limit == 0.0 or traffic > limit:
			_below.erase(s)
			if s.draining:
				s.draining = false
			elif not s.alive and not s.starting() and not s.broken:
				s.boot()
				last_action = "Started %s at %.1f/s" % [s.short_name(), traffic]
		elif s.alive and not s.draining:
			_below[s] = _below.get(s, 0.0) + delta
			if _below[s] >= OFF_AFTER:
				_below.erase(s)
				s.drain()
				last_action = "Stopped %s at %.1f/s" % [s.short_name(), traffic]


## Requests per second above which a server is switched on; 0 means always on.
func threshold(server: Server) -> float:
	return _thresholds.get(server, 0.0)


func step_threshold(server: Server, up: bool) -> void:
	_thresholds[server] = clampf(threshold(server) + (STEP if up else -STEP), 0.0, MAX_THRESHOLD)


## Seconds until a server is switched off for quiet traffic, or -1.
func off_in(server: Server) -> float:
	return OFF_AFTER - _below[server] if server in _below else -1.0


func running_capacity() -> float:
	return servers().filter(func(s: Server) -> bool: return s.alive and not s.draining).reduce(func(total: float, s: Server) -> float: return total + s.capacity(), 0.0)


func servers() -> Array[Server]:
	var found: Array[Server] = []
	for d in downstream:
		if is_instance_valid(d) and d is Server:
			found.append(d)
	return found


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
	return "Auto mode starts extra servers when traffic rises past their limit, and shuts them down once traffic stays quiet. Set a server to Always to keep it running."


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


## How busy a device is; only servers report load for now.
func _load_of(d: Device) -> int:
	return d.current_load() if d is Server else 0
