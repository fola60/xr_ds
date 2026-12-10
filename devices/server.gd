class_name Server
extends Device
## A backend server. Arriving requests wait in a queue; each CPU core works on one at a time.
## Waiting requests and stored data share its memory. Without a database every write is stored
## on every server, and a server whose memory fills up crashes, losing its data.
## Its stats come from its parts: the default (base) server has a 1-core 1 GHz CPU and 1 GB RAM.

signal request_handled(server: Server, payload: Dictionary)

const WORK_PER_REQUEST := 0.4 ## Seconds one request takes on a 1 GHz core.
const QUEUE_PER_GB := 8 ## Queue slots per free GB of memory.
const MB_PER_GB := 1000
const REQUEST_MB := MB_PER_GB / QUEUE_PER_GB
const RECORD_MB := 25.0 ## Memory one stored record takes on a server without a database.
const REBOOT_TIME := 10.0
const RATE_WINDOW := 6.0
const LINE_START := 0.18
const LINE_GAP := 0.06

@export var server_name := "Server"
@export var color := Color(0.3, 0.7, 1.0) ## The stripe on the front panel.
@export var cpu: CPUPart = preload("res://parts/cpu_1core_1ghz.tres")
@export var ram: RAMPart = preload("res://parts/ram_1gb.tres")
@export var ram_slots = []
@export var ram_slot_size = 2
var process_time: float: ## Seconds to handle one request, from the CPU clock.
	get: return WORK_PER_REQUEST / cpu.clock_ghz
var max_queue: int: ## Requests that can wait before new ones are dropped, from free memory.
	get: return maxi(0, floori((memory_mb() - stored_mb) / REQUEST_MB))

var alive := true
var down_reason := ""
var stored_mb := 0.0
var errors := 0
var queue: Array[Request] = [] ## Waiting for a free core (parked: hidden and still).
var handled := 0
var dropped := 0

var _working: Array[Dictionary] = [] ## Being processed: {"request": Request, "left": seconds}.
var _flash_left := 0.0 ## Seconds the status light stays red after a drop.
var _arrivals: Array[float] = []
var _reboot_left := 0.0
var _preview: ServerPreview

# The model shows the server's state: one RAM stick per GB, a heatsink for the CPU's speed,
# a light per core (lit while busy), 8 queue lights per GB (lit as requests wait, green to red)
# and a status light (green, red when down or dropping).
@onready var _model: Node3D = $Model
@onready var _label: Label3D = $Label3D
@onready var _core_lights: Array[Node3D] = _find_all("CoreLight%d", 2)
@onready var _queue_leds: Array[Node3D] = _find_all("QueueLed%d", 32)
@onready var _status_led: MeshInstance3D = _model.find_child("StatusLed", true, false)


func _ready() -> void:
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
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_refresh()
	if _reboot_left > 0.0:
		_reboot_left -= delta
		if _reboot_left <= 0.0:
			set_alive(true)
	if not alive:
		return
	var changed := false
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
		_add_ram(part)
	_trim_queue()
	_refresh()
	return old


func preview_part(part: ServerPart, accepted: bool) -> void:
	_preview.show_part(part, accepted)
	_refresh()


func clear_preview() -> void:
	_preview.clear()
	_refresh()


func memory_gb() -> int:
	var total := ram.gb
	for stick: RAMPart in ram_slots:
		total += stick.gb
	return total


func memory_mb() -> float:
	return memory_gb() * MB_PER_GB


func request_mb() -> float:
	return (queue.size() + _working.size()) * REQUEST_MB


func capacity() -> float:
	return capacity_of(cpu)


static func capacity_of(part: CPUPart) -> float:
	return part.cores * part.clock_ghz / WORK_PER_REQUEST


func arrival_rate() -> float:
	var now := _now()
	while not _arrivals.is_empty() and now - _arrivals[0] > RATE_WINDOW:
		_arrivals.pop_front()
	return _arrivals.size() / RATE_WINDOW


func busy_cores() -> int:
	return _working.size()


func display_name() -> String:
	return server_name


func panel_settings() -> Array[DeviceSetting]:
	return [DeviceSetting.toggle(&"power", func() -> bool: return alive, set_alive)]


## Coins per minute for this server's parts.
func parts_upkeep() -> int:
	return cpu.upkeep + ram.upkeep


## Outstanding work
func current_load() -> int:
	return in_flight + queue.size() + _working.size()


func set_alive(value: bool, reason := "Switched off") -> void:
	alive = value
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
	_refresh()


func entry_point(req: Request) -> Vector3:
	return _slot(req, queue.size())


func _slot(req: Request, index: int) -> Vector3:
	var back := req.global_position - global_position
	back.y = 0.0
	return global_position + back.normalized() * (LINE_START + index * LINE_GAP)


func receive(req: Request) -> void:
	in_flight -= 1
	_arrivals.append(_now())
	if not alive or queue.size() >= max_queue:
		_drop(req)
		_flash_dropped()
	else:
		queue.append(req)
	_refresh()


## After the CPU work: hand it to the database, or answer from data held in memory.
func _finish(req: Request) -> void:
	var store := data_store()
	if store:
		Device.send(req, store)
		return
	req.respond()
	if req.payload.get("type") == "POST":
		for server in _replicas():
			server.store_record()


func store_record() -> void:
	stored_mb += RECORD_MB
	if stored_mb + REQUEST_MB > memory_mb():
		crash("Out of memory")
	else:
		_trim_queue()
		_refresh()


func crash(reason: String) -> void:
	set_alive(false, reason)
	stored_mb = 0.0
	_reboot_left = REBOOT_TIME


func _replicas() -> Array[Server]:
	var found: Array[Server] = [self]
	for node in get_tree().get_nodes_in_group(&"devices"):
		if node is Server and node != self and node.alive and node.data_store() == null:
			found.append(node)
	return found


func _trim_queue() -> void:
	while queue.size() > max_queue:
		_drop(queue.pop_back())


func _on_connections_changed() -> void:
	if data_store():
		stored_mb = 0.0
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
	PartVisuals.show_cpu(_model, cpu)
	PartVisuals.show_ram(_model, ram)
	for i in _core_lights.size():
		_set_led(_core_lights[i], PartVisuals.GREEN if alive and i < _working.size() else PartVisuals.OFF)

	# Queue lights: as many as the queue holds, lit as it fills, colour by how full.
	var fill := float(queue.size()) / max_queue
	var lit_color := PartVisuals.GREEN if fill < 0.5 else (PartVisuals.AMBER if fill < 0.85 else PartVisuals.RED)
	for i in _queue_leds.size():
		_queue_leds[i].visible = i < max_queue
		_set_led(_queue_leds[i], lit_color if i < queue.size() else PartVisuals.OFF)

	for i in queue.size():
		queue[i].wait_at(_slot(queue[i], i))

	var status_ok := alive and _flash_left <= 0.0
	_set_led(_status_led, PartVisuals.GREEN if status_ok else PartVisuals.RED)

	_label.text = server_name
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

func _is_free_slot():
	if len(ram_slots) < ram_slot_size:
		return true
	return false

func _add_ram(ram_part: RAMPart):
	if _is_free_slot():
		ram_slots.append(ram_part)
		return
	var lowest_gb_idx = 0
	var lowest = 1000
	for i in range(len(ram_slots)):
		var cur: RAMPart = ram_slots[i]
		if cur.gb < lowest:
			lowest_gb_idx = i
			lowest = cur.gb
	ram_slots[lowest_gb_idx] = ram_part
	
