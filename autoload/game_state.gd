extends Node

signal latency_recorded(latency: float)

const WINDOW := 20.0 ## Seconds of finished requests the percentiles cover.
const PERCENTILES: Array[int] = [50, 75, 90, 95, 99]
const TUBE := 30 ## Balls a percentile's tube holds. One drops per second over target, one drains per second under; a full tube ends the run.
const MINUTE_BONUS := 20 ## Coins per percentile target met at each minute check.
const MINUTE_PENALTY := 10 ## Coins lost per percentile target missed at each minute check.

## SLA target per percentile, in seconds of latency (landing on the source to leaving it).
## Defaults suit a single base server: an idle request takes 0.4 s and each one queued ahead
## adds 0.4 s, so p50 allows ~1 queued and p99 ~5; a full 8-slot queue fails everything.
## Levels can pass their own targets to start_run().
const DEFAULT_SLA_TARGETS := {50: 1.0, 99: 2.5}
var sla_targets := DEFAULT_SLA_TARGETS.duplicate()
var percentiles := {}
var failing := {}

var coins := 0
var recent: Array[Vector2] = []

var next_check_in := 60.0 ## Seconds until the next minute bonus/penalty check.
var run_over := false
var lost_on := 0
var grace := false
var clock := 0.0


func _init() -> void:
	for p in PERCENTILES:
		percentiles[p] = 0.0
		failing[p] = 0.0


func _enter_tree() -> void:
	# Servers can appear at any time (scene load, bought mid-run), so watch the whole tree.
	# Connected here, not in _ready: at startup the main scene's nodes enter the tree
	# before this autoload's _ready runs, so _ready would miss them.
	get_tree().node_added.connect(_on_node_added)


## Resets everything for a fresh run. Levels call this when they load, including on restart.
func start_run(targets := DEFAULT_SLA_TARGETS, starting_coins := 0) -> void:
	sla_targets = fill_targets(targets)
	for p in PERCENTILES:
		percentiles[p] = 0.0
		failing[p] = 0.0
	coins = starting_coins
	recent.clear()
	next_check_in = 60.0
	run_over = false
	grace = false


func _process(delta: float) -> void:
	clock += delta
	if not recent.is_empty() and recent[0].x < clock - WINDOW:
		_measure()
	if run_over:
		return
	for p in PERCENTILES:
		var over: bool = percentiles[p] > sla_targets[p] and not grace
		failing[p] = clampf(failing[p] + (delta if over else -delta), 0.0, TUBE)
		if failing[p] >= TUBE and not run_over:
			run_over = true
			lost_on = p
	if grace:
		return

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
	if payload.get("rejected", false):
		return
	if payload.get("error", false) or payload.get("gave_up", false):
		_record(INF) # A failed request counts like a dropped one.
		return
	var latency := float(payload.get("finished_at", _now())) - float(payload.get("sent_at", _now())) - float(payload.get("travel", 0.0))
	_record(latency)
	coins += _pay_for(latency)


func _on_request_dropped(_device: Device, _payload: Dictionary) -> void:
	# A dropped request never finishes, so it counts as slower than any target.
	_record(INF)


## Faster requests pay more.
func _pay_for(latency: float) -> int:
	if latency <= sla_targets[50]:
		return 10
	if latency <= sla_targets[99]:
		return 5
	return 1


func _record(latency: float) -> void:
	recent.append(Vector2(clock, latency))
	_measure()
	latency_recorded.emit(latency)


func forget() -> void:
	recent.clear()
	_measure()


func _measure() -> void:
	while not recent.is_empty() and recent[0].x < clock - WINDOW:
		recent.pop_front()
	var sorted := recent.map(func(r: Vector2) -> float: return r.y)
	sorted.sort()
	for p in PERCENTILES:
		percentiles[p] = sorted[rank(p, sorted.size())] if not sorted.is_empty() else 0.0


func balls(percentile: int) -> int:
	return floori(failing[percentile])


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
