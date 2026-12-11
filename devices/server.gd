class_name Server
extends Device
## A backend server. Arriving requests wait in a short line; each CPU core works on one at a time.
## Its RAM holds data: requests for data it holds are answered without a trip to the database.
## Without a database the data only lives in its RAM, and a server whose memory fills up crashes.
## Its stats come from its parts: the default (base) server has a 1-core 1 GHz CPU and one 1 GB stick
## in the first of its four RAM slots.

signal request_handled(server: Server, payload: Dictionary)

const WORK_PER_REQUEST := 0.4 ## Seconds one request takes on a 1 GHz core.
const WAIT_LINE := 8 ## Requests that can wait for a core before new ones are dropped.
const MB_PER_GB := 1000
const RECORD_MB := 500.0 ## Memory one user's data takes.
const REBOOT_TIME := 10.0
const DATA_HEAVY := 0.5 ## Share of memory held by data before the warning shows.
const RAM_SLOTS := 4
const RATE_WINDOW := 6.0
const SPIKE_WINDOW := 2.0
const LINE_START := 0.18
const LINE_GAP := 0.06
const CHASSIS_UPKEEP := 120

@export var server_name := "Server"
@export var color := Color(0.3, 0.7, 1.0) ## The stripe on the front panel.
@export var cpu: CPUPart = preload("res://parts/cpu_1core_1ghz.tres")
@export var ram: RAMPart = preload("res://parts/ram_1gb.tres") ## The stick in the first slot at the start.
var ram_slots: Array[RAMPart] = [] ## One entry per slot, null when empty.
var process_time: float: ## Seconds to handle one request, from the CPU clock.
	get: return WORK_PER_REQUEST / cpu.clock_ghz

var alive := true
var broken := false
var draining := false
var down_reason := ""
var data: Array = [] ## Keys held in memory when no database is connected.
var errors := 0
var queue: Array[Request] = [] ## Waiting for a free core (parked: hidden and still).
var handled := 0
var dropped := 0

var _working: Array[Dictionary] = [] ## Being processed: {"request": Request, "left": seconds}.
var _flash_left := 0.0 ## Seconds the status light stays red after a drop.
var _arrivals: Array[float] = []
var _earnings: Array[Vector2] = [] ## (time, coins) paid for responses this server handled.
var _reboot_left := 0.0
var _awaiting: Array[Request] = []
var _preview: ServerPreview
var _last_oom_drop := false
var _last_buzz := -INF

# The model shows the server's state: one RAM stick per GB, a heatsink for the CPU's speed,
# a light per core (lit while busy), a light per place in the wait line (green to red)
# and a status light (green, red when down or dropping).
@onready var _model: Node3D = $Model
@onready var _core_lights: Array[Node3D] = _find_all("CoreLight%d", 2)
@onready var _queue_leds: Array[Node3D] = _find_all("QueueLed%d", 32)
@onready var _status_led: MeshInstance3D = _model.find_child("StatusLed", true, false)


func _ready() -> void:
	ram_slots.resize(RAM_SLOTS)
	ram_slots[0] = ram
	for i in RAM_SLOTS:
		var grip := RamGrip.new()
		grip.index = i
		add_child(grip)
		grip.position = to_local(_model.find_child("RamStick%d" % (i + 1), true, false).global_position)
	connections_changed.connect(_on_connections_changed)
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = color
	stripe_mat.emission_enabled = true
	stripe_mat.emission = color * 0.5
	(_model.find_child("Stripe", true, false) as MeshInstance3D).material_override = stripe_mat
	_preview = ServerPreview.new()
	add_child(_preview)
	_refresh()


func _process(delta: float) -> void:
	for i in range(_awaiting.size() - 1, -1, -1):
		var req: Request = _awaiting[i] if is_instance_valid(_awaiting[i]) else null
		if req == null or req.is_response:
			_awaiting.remove_at(i)
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_refresh()
	if _reboot_left > 0.0:
		_reboot_left -= delta
		if _reboot_left <= 0.0:
			broken = false
			set_alive(true)
	if not alive:
		return
	if draining and current_load() == 0 and _awaiting.is_empty():
		set_alive(false, "Scaled down")
		return
	var changed := false
	for i in range(queue.size() - 1, -1, -1):
		var q: Request = queue[i]
		if not is_instance_valid(q):
			queue.remove_at(i)
			changed = true
		elif q.is_expired():
			queue.remove_at(i)
			_last_oom_drop = false
			_drop(q)
			changed = true
	while _working.size() < cpu.cores and not queue.is_empty():
		var next: Request = queue.pop_front()
		next.park()
		_working.append({"request": next, "left": process_time})
		changed = true
	for i in range(_working.size() - 1, -1, -1):
		_working[i].left -= delta
		if _working[i].left <= 0.0:
			var req: Request = _working[i].request
			_working.remove_at(i)
			handled += 1
			request_handled.emit(self, req.payload)
			_finish(req)
			if not alive:
				return
			changed = true
	if changed:
		_refresh()


## Swaps in a new part and returns the one it replaced 
func install(part: ServerPart) -> ServerPart:
	var old: ServerPart = null
	if part is CPUPart:
		old = cpu
		cpu = part
	elif part is RAMPart:
		var slot := ram_target()
		old = ram_slots[slot]
		ram_slots[slot] = part
	_memory_changed()
	return old


## The slot a new stick goes into: the first empty one, or else the smallest stick's.
func ram_target() -> int:
	var smallest := 0
	for i in RAM_SLOTS:
		if ram_slots[i] == null:
			return i
		if ram_slots[i].gb < ram_slots[smallest].gb:
			smallest = i
	return smallest


## Pulls the stick out of a slot and returns it.
func remove_ram(slot: int) -> RAMPart:
	var part := ram_slots[slot]
	if part:
		ram_slots[slot] = null
		_memory_changed()
	return part


func preview_part(part: ServerPart, accepted: bool) -> void:
	_preview.show_part(part, accepted)
	_refresh()


func clear_preview() -> void:
	_preview.clear()
	_refresh()


func memory_gb() -> int:
	var total := 0
	for stick in ram_slots:
		if stick:
			total += stick.gb
	return total


func memory_mb() -> float:
	return memory_gb() * MB_PER_GB


## How many users' data fits in memory.
func data_capacity() -> int:
	return floori(memory_mb() / RECORD_MB)


func data_mb() -> float:
	return data.size() * RECORD_MB


func inflight_mb() -> float:
	var total := 0.0
	for req in queue:
		if is_instance_valid(req):
			total += float(req.payload.get("mem_mb", 0.0))
	for job in _working:
		var req: Request = job.request
		if is_instance_valid(req):
			total += float(req.payload.get("mem_mb", 0.0))
	for req in _awaiting:
		if is_instance_valid(req):
			total += float(req.payload.get("mem_mb", 0.0))
	return total


func used_memory_mb() -> float:
	return data_mb() + inflight_mb()


func capacity() -> float:
	return capacity_of(cpu)


static func capacity_of(part: CPUPart) -> float:
	return part.cores * part.clock_ghz / WORK_PER_REQUEST


func arrival_rate() -> float:
	var now := _now()
	while not _arrivals.is_empty() and now - _arrivals[0] > RATE_WINDOW:
		_arrivals.pop_front()
	return _arrivals.size() / RATE_WINDOW


func _burst_rate() -> float:
	var now := _now()
	return _arrivals.filter(func(t: float) -> bool: return now - t <= SPIKE_WINDOW).size() / SPIKE_WINDOW


func earn(coins: int) -> void:
	_earnings.append(Vector2(_now(), coins))


func earn_rate() -> float:
	var now := _now()
	while not _earnings.is_empty() and now - _earnings[0].x > RATE_WINDOW:
		_earnings.pop_front()
	var total := 0.0
	for e in _earnings:
		total += e.y
	return total / RATE_WINDOW


func busy_cores() -> int:
	return _working.size()


func display_name() -> String:
	return server_name


func alert() -> Array:
	if starting():
		return ["Starting %d" % ceili(_reboot_left), PartVisuals.AMBER]
	if draining:
		return ["Draining", PartVisuals.AMBER]
	if not alive:
		if down_reason in ["Switched off", "Scaled down"]:
			return []
		return [down_reason + (" %d" % ceili(_reboot_left) if _reboot_left > 0.0 else ""), PartVisuals.RED]
	if memory_gb() == 0:
		return ["No RAM", PartVisuals.RED]
	if memory_mb() > 0.0 and used_memory_mb() / memory_mb() >= DATA_HEAVY:
		return ["Memory %d%%" % roundi(100.0 * used_memory_mb() / memory_mb()), PartVisuals.AMBER]
	return super()


func drop_alert() -> String:
	if memory_gb() == 0:
		return "No RAM"
	return "Memory full" if _last_oom_drop else "Queue full"


func drop_cause() -> Array:
	var who := short_name()
	if not alive:
		match down_reason:
			"Out of memory":
				return ["%s ran out of memory and crashed" % who, "Without a database all data stays in server RAM. Add a database."]
			"Switched off":
				return ["Too few servers were switched on", "Keep enough servers on for the busiest moments."]
		return ["%s went down" % who, "One server is a single point of failure. Run two behind a load balancer."]
	if memory_gb() == 0:
		return ["%s had no RAM" % who, "A server cannot run without RAM. Put a stick back in."]
	if _last_oom_drop:
		return ["%s ran out of memory waiting on data" % who, "Slow database answers hold requests in server RAM. Add a cache in front of the database."]
	if _burst_rate() > capacity() * 2.0:
		return ["%s was hit by a spike" % who, "Requests arrived far faster than it works. A message queue holds a burst until servers catch up."]
	return ["%s could not keep up" % who, "More requests arrived than it could handle. Add servers or a faster CPU."]


func panel_settings() -> Array[DeviceSetting]:
	return [DeviceSetting.toggle(&"power", func() -> bool: return alive, toggle_power)]


func help_text() -> String:
	return "The server handles requests and can queue up to 8 at a time. Running out of memory crashes the server. It takes 10s to boot on."


func toggle_power(on: bool) -> void:
	if broken:
		return
	if on:
		boot()
	else:
		set_alive(false, "Switched off")


func upkeep() -> int:
	return CHASSIS_UPKEEP + parts_upkeep() if alive or starting() else 0


## Coins per minute for this server's parts.
func parts_upkeep() -> int:
	var total := cpu.upkeep
	for stick: RAMPart in ram_slots if not ram_slots.is_empty() else [ram]:
		if stick:
			total += stick.upkeep
	return total


## Coins the server's parts cost.
func parts_price() -> int:
	var total := cpu.price
	for stick in ram_slots:
		if stick:
			total += stick.price
	return total


## Outstanding work
func current_load() -> int:
	return in_flight + queue.size() + _working.size()


## Whether it can take another request without dropping one.
func has_room() -> bool:
	return alive and not draining and memory_gb() > 0 and current_load() < cpu.cores + WAIT_LINE


func boot(duration := REBOOT_TIME) -> void:
	if alive or broken or _reboot_left > 0.0:
		return
	down_reason = "Starting"
	_reboot_left = duration
	_refresh()


func drain() -> void:
	draining = alive


func starting() -> bool:
	return not alive and down_reason == "Starting"


func boot_left() -> float:
	return _reboot_left


func set_alive(value: bool, reason := "Switched off") -> void:
	alive = value
	draining = false
	down_reason = "" if alive else reason
	if alive:
		_reboot_left = 0.0
	else:
		for req in queue:
			_drop(req)
		for job in _working:
			_drop(job.request)
		queue.clear()
		_working.clear()
		_awaiting.clear()
		data.clear()
	_refresh()


func entry_point(req: Request) -> Vector3:
	return _slot(req, _line_length(queue.size()))


func _line_length(count: int) -> float:
	var length := LINE_START
	for i in count:
		length += LINE_GAP
	return length


func _slot(req: Request, distance: float) -> Vector3:
	var back := req.global_position - global_position
	back.y = 0.0
	return global_position + back.normalized() * distance


func receive(req: Request) -> void:
	in_flight -= 1
	_arrivals.append(_now())
	var req_mem := float(req.payload.get("mem_mb", 0.0))
	if not alive or memory_gb() == 0 or queue.size() >= WAIT_LINE:
		_last_oom_drop = false
		_drop(req)
		_flash_dropped()
	elif req_mem > 0.0 and used_memory_mb() + req_mem > memory_mb():
		_last_oom_drop = true
		_drop(req)
		_flash_dropped()
	else:
		queue.append(req)
	_refresh()


## After the CPU work: with a database or cache, servers are stateless and fetch GETs from it.
## Without a database, writes live in RAM (crashing if full) and reads fail if shared data is required.
func _finish(req: Request) -> void:
	if GameState.clock - _last_buzz >= 0.06:
		_last_buzz = GameState.clock
		Sfx.play(&"process", global_position)
	req.payload["server"] = self
	var key = req.payload.get("key")
	var store := data_store()
	if req.payload.get("type") == "POST":
		req.respond()
		if store:
			_write_behind(key, store)
		else:
			_keep(key)
	elif store != null:
		_awaiting.append(req)
		Device.send(req, store)
	elif req.payload.get("needs_data", false) and key not in data:
		GameState.note(["%s had no database for user data" % short_name(), "Connect servers to a database (or a cache in front of one)."])
		req.respond(true)
	else:
		req.respond()


func _write_behind(key, store: Device) -> void:
	var copy: Request = load("res://requests/request.tscn").instantiate()
	copy.payload = {"type": "POST", "key": key, "background": true}
	copy.hops.append(self)
	get_parent().add_child(copy)
	copy.global_position = global_position
	copy.origin = global_position
	Device.send(copy, store)


## Holds a user's data in memory. With a database the least recently used data makes room;
## without one there is nowhere else for it, so a full server crashes.
func _keep(key) -> void:
	if key == null:
		return
	data.erase(key)
	data.append(key)
	_fit_data()


func _fit_data() -> void:
	if data.size() <= data_capacity():
		return
	if data_store() == null and alive:
		crash("Out of memory")
		return
	while data.size() > data_capacity():
		data.pop_front()


func crash(reason: String, duration := REBOOT_TIME) -> void:
	broken = true
	set_alive(false, reason)
	_reboot_left = duration
	_refresh()


func _memory_changed() -> void:
	_fit_data()
	_refresh()


func _on_connections_changed() -> void:
	if data_store() != null and not data.is_empty():
		data.clear()
	_refresh()


func data_store() -> Device:
	for d in downstream:
		if is_instance_valid(d) and (d is Database or d is Cache):
			return d
	return null


## The database this server is connected to, if any.
func database() -> Database:
	for d in downstream:
		if is_instance_valid(d) and d is Database:
			return d
	return null


func _drop(req: Request) -> void:
	dropped += 1
	request_dropped.emit(self, req.payload)
	req.queue_free()


func _refresh() -> void:
	if _preview:
		_preview.unmark()
	PartVisuals.show_cpu(_model, cpu)
	PartVisuals.show_ram(_model, ram_slots)
	for grip in find_children("*", "RamGrip", false, false):
		(grip as RamGrip).set_filled(ram_slots[grip.index] != null)
	for i in _core_lights.size():
		_set_led(_core_lights[i], PartVisuals.GREEN if alive and i < _working.size() else PartVisuals.OFF)

	# Wait line lights: lit as it fills, colour by how full.
	var fill := float(queue.size()) / WAIT_LINE
	var lit_color := PartVisuals.GREEN if fill < 0.5 else (PartVisuals.AMBER if fill < 0.85 else PartVisuals.RED)
	for i in _queue_leds.size():
		_queue_leds[i].visible = i < WAIT_LINE
		_set_led(_queue_leds[i], lit_color if i < queue.size() else PartVisuals.OFF)

	for i in queue.size():
		queue[i].wait_at(_slot(queue[i], _line_length(i)))

	var status_ok := alive and _flash_left <= 0.0
	_set_led(_status_led, PartVisuals.GREEN if status_ok else PartVisuals.RED)

	if _preview:
		_preview.decorate(_model)


func _flash_dropped() -> void:
	_flash_left = 0.15
	_refresh()


func _set_led(node: Node3D, color: Color) -> void:
	(node as MeshInstance3D).material_override = PartVisuals.led(color)


func _now() -> float:
	return GameState.clock


## Finds numbered pieces of the model, e.g. RamStick1..4.
func _find_all(pattern: String, count: int) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for i in count:
		found.append(_model.find_child(pattern % (i + 1), true, false))
	return found
