class_name Server
extends Device
## A backend server. Arriving requests wait in a queue; each CPU core works on one at a time.
## A server that is down, or whose queue is full, drops what arrives.
## Its stats come from its parts: the default (base) server has a 1-core 1 GHz CPU and 1 GB RAM.

signal request_handled(server: Server, payload: Dictionary)

const WORK_PER_REQUEST := 0.4 ## Seconds one request takes on a 1 GHz core.
const QUEUE_PER_GB := 8 ## Queue slots per GB of RAM.
const RATE_WINDOW := 6.0
const LINE_START := 0.18
const LINE_GAP := 0.06

@export var server_name := "Server"
@export var color := Color(0.3, 0.7, 1.0) ## The stripe on the front panel.
@export var cpu: CPUPart = preload("res://parts/cpu_1core_1ghz.tres")
@export var ram: RAMPart = preload("res://parts/ram_1gb.tres")
@export var starts_with_data := false ## True for the original server, which already holds every key.
@export var ram_slots = []
@export var ram_slot_size = 2
var process_time: float: ## Seconds to handle one request, from the CPU clock.
	get: return WORK_PER_REQUEST / cpu.clock_ghz
var max_queue: int: ## Requests that can wait before new ones are dropped, from RAM.
	get: return ram.gb * QUEUE_PER_GB

var alive := true
var stored_keys := {} ## Keys this server holds locally (used only without a database).
var errors := 0
var queue: Array[Request] = [] ## Waiting for a free core (parked: hidden and still).
var handled := 0
var dropped := 0

var _working: Array[Dictionary] = [] ## Being processed: {"request": Request, "left": seconds}.
var _flash_left := 0.0 ## Seconds the status light stays red after a drop.
var _arrivals: Array[float] = []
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
	connections_changed.connect(_refresh)
	if starts_with_data:
		for key in Request.KEY_COUNT:
			stored_keys[key] = true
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
	while queue.size() > max_queue: # Less RAM than before: what no longer fits is dropped.
		_drop(queue.pop_back())
	_refresh()
	return old


func preview_part(part: ServerPart, accepted: bool) -> void:
	_preview.show_part(part, accepted)
	_refresh()


func clear_preview() -> void:
	_preview.clear()
	_refresh()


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


func set_alive(value: bool) -> void:
	alive = value
	if not alive:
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


## After the CPU work: hand it to the database, or answer from local data.
## response flies back 
func _finish(req: Request) -> void:
	var db := database()
	if db:
		Device.send(req, db)
		return
	var key = req.payload.get("key")
	if key == null: # Test traffic with no data attached.
		req.respond()
	elif req.payload.get("type") == "POST":
		stored_keys[key] = true
		req.respond()
	elif key in stored_keys:
		req.respond()
	else:
		errors += 1
		req.respond(true) # This server never saw that data.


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
	return Time.get_ticks_msec() / 1000.0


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
	
