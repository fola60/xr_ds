class_name MessageQueue
extends Device
## Holds requests during a spike and hands them on as fast as servers can take them.

const COLUMNS := 5
const ROWS := 3
const GAP := 0.065
const BASE := -0.39

@export var capacity := 60
@export var broker_time := 0.2 ## Seconds a request waits in the broker before dispatch.

var queue: Array[Request] = []
var forwarded := 0
var dropped := 0
var _arrived: Dictionary = {} ## Request -> clock when it entered the queue.
var _last_timeout := false


func _process(_delta: float) -> void:
	var moved := false
	for i in range(queue.size() - 1, -1, -1):
		var req: Request = queue[i]
		if not is_instance_valid(req):
			queue.remove_at(i)
			moved = true
		elif req.is_expired():
			queue.remove_at(i)
			_arrived.erase(req)
			_last_timeout = true
			dropped += 1
			request_dropped.emit(self, req.payload)
			req.queue_free()
			moved = true
	while not queue.is_empty():
		var head: Request = queue[0]
		if GameState.clock - float(_arrived.get(head, 0.0)) < broker_time:
			break
		var to := _free_target()
		if to == null:
			break
		forwarded += 1
		_arrived.erase(head)
		Device.send(queue.pop_front(), to)
		moved = true
	if moved:
		for i in queue.size():
			queue[i].wait_at(_spot(i), true)


func receive(req: Request) -> void:
	in_flight -= 1
	if queue.size() >= capacity:
		_last_timeout = false
		dropped += 1
		request_dropped.emit(self, req.payload)
		req.queue_free()
		return
	queue.append(req)
	_arrived[req] = GameState.clock
	req.wait_at(_spot(queue.size() - 1), true)


func entry_point(_req: Request) -> Vector3:
	return _spot(mini(queue.size(), capacity - 1))


func drop_alert() -> String:
	return "Timed out" if _last_timeout else "Queue full"


func drop_cause() -> Array:
	if _last_timeout:
		return ["Requests timed out waiting in %s" % short_name(), "Queues hold short bursts, not long outages or sustained overload."]
	if _free_target() == null and downstream.is_empty():
		return ["%s had no servers to hand requests to" % short_name(), "Connect the queue to servers or a load balancer."]
	return ["%s overflowed" % short_name(), "It filled faster than servers could empty it. Add servers or a faster CPU."]


func display_name() -> String:
	return "Message Queue"


func upkeep() -> int:
	return 60


func has_room() -> bool:
	return queue.size() + in_flight < capacity


func current_load() -> int:
	return queue.size() + in_flight


func help_text() -> String:
	return "Wire Internet -> Message Queue -> Server(s) or Load Balancer, or place it after a Load Balancer. Holds extra requests during sudden bursts and sends them on as room opens up. Requests that wait too long will still time out."


func _spot(i: int) -> Vector3:
	var cell := Vector3(i % COLUMNS - (COLUMNS - 1) / 2.0, floori(i / float(COLUMNS * ROWS)), floori(i / float(COLUMNS)) % ROWS - (ROWS - 1) / 2.0)
	return global_transform * (cell * GAP + Vector3(0, BASE, 0))


func _free_target() -> Device:
	var best: Device = null
	for d in downstream:
		if is_instance_valid(d) and (d is Server or d is LoadBalancer) and d.has_room() and (best == null or d.current_load() < best.current_load()):
			best = d
	return best
