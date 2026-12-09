extends Node

signal latency_recorded(latency: float)

const WINDOW := 100
const FAIL_LIMIT := 30.0 ## Seconds the p50 target can fail before the run ends.
const MINUTE_BONUS := 20 ## Coins per percentile target met at each minute check.
const MINUTE_PENALTY := 10 ## Coins lost per percentile target missed at each minute check.

## SLA target per percentile, in seconds of latency (landing on the source to leaving it).
## Defaults suit a single base server: an idle request takes 0.4 s and each one queued ahead
## adds 0.4 s, so p50 allows ~1 queued and p99 ~5; a full 8-slot queue fails everything.
## Levels can pass their own targets to start_run().
const DEFAULT_SLA_TARGETS := {50: 1.0, 99: 2.5}
var sla_targets := DEFAULT_SLA_TARGETS.duplicate()
var percentiles := {50: 0.0, 99: 0.0}

var coins := 0
var recent: Array[float] = []

var next_check_in := 60.0 ## Seconds until the next minute bonus/penalty check.
var p50_failing_for := 0.0 ## Seconds the p50 target has been failing in a row.
var run_over := false
var grace := false
var clock := 0.0


func _enter_tree() -> void:
	# Servers can appear at any time (scene load, bought mid-run), so watch the whole tree.
	# Connected here, not in _ready: at startup the main scene's nodes enter the tree
	# before this autoload's _ready runs, so _ready would miss them.
	get_tree().node_added.connect(_on_node_added)


## Resets everything for a fresh run. Levels call this when they load, including on restart.
func start_run(targets := DEFAULT_SLA_TARGETS, starting_coins := 0) -> void:
	sla_targets = targets.duplicate()
	for p in percentiles:
		percentiles[p] = 0.0
	coins = starting_coins
	recent.clear()
	next_check_in = 60.0
	p50_failing_for = 0.0
	run_over = false
	grace = false


func _process(delta: float) -> void:
	clock += delta
	if run_over or grace:
		return

	if percentiles[50] > sla_targets[50]:
		p50_failing_for += delta
		if p50_failing_for >= FAIL_LIMIT:
			run_over = true
	else:
		p50_failing_for = 0.0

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
	recent.append(latency)
	if recent.size() > WINDOW:
		recent.pop_front()
	var sorted := recent.duplicate()
	sorted.sort()
	for p in percentiles:
		percentiles[p] = sorted[rank(p, sorted.size())]
	latency_recorded.emit(latency)


func rank(percentile: int, count: int) -> int:
	return int(percentile / 100.0 * (count - 1))


func _minute_check() -> void:
	for p in percentiles:
		coins += MINUTE_BONUS if percentiles[p] <= sla_targets[p] else -MINUTE_PENALTY


func _now() -> float:
	return clock
