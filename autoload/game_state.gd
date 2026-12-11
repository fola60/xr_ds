extends Node

signal latency_recorded(latency: float)

const STAR_SHARES: Array[float] = [0.99, 0.999]
const WINDOW := 20.0 ## Seconds of finished requests the percentiles cover.
const PERCENTILES: Array[int] = [50, 75, 90, 95, 99]
const HAPPY := 100.0 ## Users start fully happy; the run ends when this reaches zero.
const FAIL_HIT := 2.0
const SLOW_HIT := 0.5
const ON_TIME_GAIN := 0.2
const MINUTE_BONUS := 20 ## Coins per percentile target met at each minute check.
const MINUTE_PENALTY := 10 ## Coins lost per percentile target missed at each minute check.

## SLA target per percentile, in seconds of latency (landing on the source to leaving it).
## Defaults suit a single base server: an idle request takes 0.4 s and each one queued ahead
## adds 0.4 s, so p50 allows ~1 queued and p99 ~5; a full 8-slot queue fails everything.
## Levels can pass their own targets to start_run().
const DEFAULT_SLA_TARGETS := {50: 1.0, 99: 2.5}
const DEFAULT_TIMEOUT := 8.0
var sla_targets := DEFAULT_SLA_TARGETS.duplicate()
var request_timeout := DEFAULT_TIMEOUT
var fast_pay := 10
var mid_pay := 5
var percentiles := {}
var average_latency := 0.0

var coins := 0
var recent: Array[Vector2] = []
var key_versions := {} ## Latest write version per key, so separate databases detect stale reads.

var next_check_in := 60.0 ## Seconds until the next minute bonus/penalty check.
var run_over := false
var happiness := HAPPY
var answered := 0
var failed := 0
var _owed := 0.0
var _causes: Array[Array] = []
var grace := false
var clock := 0.0


func _init() -> void:
	for p in PERCENTILES:
		percentiles[p] = 0.0
	average_latency = 0.0


func _enter_tree() -> void:
	# Servers can appear at any time (scene load, bought mid-run), so watch the whole tree.
	# Connected here, not in _ready: at startup the main scene's nodes enter the tree
	# before this autoload's _ready runs, so _ready would miss them.
	get_tree().node_added.connect(_on_node_added)


## Resets everything for a fresh run. Levels call this when they load, including on restart.
func start_run(targets := DEFAULT_SLA_TARGETS, starting_coins := 0, timeout := DEFAULT_TIMEOUT, pay := 10) -> void:
	sla_targets = fill_targets(targets)
	request_timeout = timeout
	fast_pay = pay
	mid_pay = maxi(1, pay / 2)
	for p in PERCENTILES:
		percentiles[p] = 0.0
	average_latency = 0.0
	happiness = HAPPY
	answered = 0
	failed = 0
	_owed = 0.0
	coins = starting_coins
	recent.clear()
	next_check_in = 60.0
	run_over = false
	grace = false
	_causes.clear()
	key_versions.clear()


func _process(delta: float) -> void:
	clock += delta
	if not recent.is_empty() and recent[0].x < clock - WINDOW:
		_measure()
	if run_over or grace:
		return
	_charge(delta)
	next_check_in -= delta
	if next_check_in <= 0.0:
		next_check_in += 60.0
		_minute_check()


func _on_node_added(node: Node) -> void:
	if node is Device:
		node.request_dropped.connect(_on_request_dropped)
	if node is Request:
		node.response_returned.connect(_on_response_returned)


## Paid when the response reaches the sky, using the latency measured inside the system.
func _on_response_returned(payload: Dictionary) -> void:
	if payload.get("error", false):
		_fail()
		return
	var latency := float(payload.get("finished_at", _now())) - float(payload.get("sent_at", _now())) - float(payload.get("travel", 0.0))
	_record(latency)
	answered += 1
	if latency > sla_targets[99]:
		note(["Requests waited too long in queues", "Servers were busy. Add capacity before queues build up."], 0.25)
		_upset(SLOW_HIT)
	else:
		happiness = minf(HAPPY, happiness + ON_TIME_GAIN)
	var pay := _pay_for(latency)
	coins += pay
	var server: Object = payload.get("server")
	if is_instance_valid(server) and server is Server:
		server.earn(pay)


func _on_request_dropped(_device: Device, payload: Dictionary) -> void:
	if not payload.get("background", false):
		_fail()


func fail_unrouted() -> void:
	note(["Users had no server to reach", "Connect the Users door to a server, load balancer, or message queue."])
	_fail()


func _fail() -> void:
	_record(INF)
	if not grace:
		failed += 1
	_upset(FAIL_HIT)


func upkeep() -> int:
	var total := 0
	for d: Device in get_tree().get_nodes_in_group(&"devices"):
		total += d.upkeep()
	return total


func _charge(delta: float) -> void:
	_owed += upkeep() * delta / 60.0
	coins -= floori(_owed)
	_owed -= floori(_owed)


func answered_share() -> float:
	return float(answered) / maxi(1, answered + failed)


func share_text() -> String:
	return "%.1f%%" % (floorf(answered_share() * 1000.0) / 10.0)


func stars() -> int:
	return 1 + STAR_SHARES.filter(func(share: float) -> bool: return answered_share() >= share).size()


func star_hint() -> String:
	var next := stars() - 1
	return "Perfect run" if next >= STAR_SHARES.size() else "Answer %s%% for %d stars" % [String.num(STAR_SHARES[next] * 100.0, 1), next + 2]


func _upset(amount: float) -> void:
	if grace or run_over:
		return
	happiness = maxf(0.0, happiness - amount)
	run_over = happiness <= 0.0


## Faster requests pay more.
func _pay_for(latency: float) -> int:
	if latency <= sla_targets[50]:
		return fast_pay
	if latency <= sla_targets[99]:
		return mid_pay
	return 1


func _record(latency: float) -> void:
	recent.append(Vector2(clock, latency))
	_measure()
	latency_recorded.emit(latency)


## Remembers something that went wrong, as [what happened, hint], for the game over screen.
func note(cause: Array, weight := 1.0) -> void:
	_causes.append([clock, cause, weight])


## The most common recent problem, as [what happened, hint], or empty.
func cause() -> Array:
	var totals := {}
	for entry in _causes:
		if entry[0] >= clock - WINDOW:
			totals[entry[1]] = totals.get(entry[1], 0.0) + entry[2]
	var best: Array = []
	for c: Array in totals:
		if best.is_empty() or totals[c] > totals[best]:
			best = c
	return best


func forget() -> void:
	recent.clear()
	_measure()


func _measure() -> void:
	while not recent.is_empty() and recent[0].x < clock - WINDOW:
		recent.pop_front()
	while not _causes.is_empty() and _causes[0][0] < clock - WINDOW:
		_causes.pop_front()
	var sorted := recent.map(func(r: Vector2) -> float: return r.y)
	sorted.sort()
	for p in PERCENTILES:
		percentiles[p] = sorted[rank(p, sorted.size())] if not sorted.is_empty() else 0.0
	var total := 0.0
	var finite := 0
	for v: float in sorted:
		if not is_inf(v):
			total += v
			finite += 1
	average_latency = total / finite if finite > 0 else (INF if not sorted.is_empty() else 0.0)


static func fill_targets(given: Dictionary) -> Dictionary:
	var result := {}
	for p in PERCENTILES:
		result[p] = given.get(p, snappedf(remap(p, 50, 99, given[50], given[99]), 0.1))
	return result


func rank(percentile: int, count: int) -> int:
	return int(percentile / 100.0 * (count - 1))


func _minute_check() -> void:
	for p in [50, 99]:
		coins += MINUTE_BONUS if percentiles[p] <= sla_targets[p] else -MINUTE_PENALTY


func _now() -> float:
	return clock
