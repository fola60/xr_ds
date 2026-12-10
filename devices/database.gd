class_name Database
extends Device
## Shared data for every server connected to it. 

@export var title := "Database"
@export var accent := Color(0.62, 0.45, 1.0)
@export var read_time := 0.15 ## Seconds per GET.
@export var write_time := 0.3 ## Seconds per POST; they carry a payload in.
@export var connections := 2 ## Requests it works on at once.
@export var max_queue := 16 ## Requests that can wait before new ones are dropped.

var queue: Array[Request] = []
var stored_keys := {}
var reads := 0
var writes := 0
var dropped := 0

var _working: Array[Dictionary] = [] ## {"request": Request, "left": seconds}.
var _material := StandardMaterial3D.new()

@onready var _discs: Node3D = $Discs
@onready var _label: Label3D = $Label3D


func _ready() -> void:
	for key in Request.KEY_COUNT:
		stored_keys[key] = true
	_material.emission_enabled = true
	for bar: MeshInstance3D in _discs.find_children("Bar*", "MeshInstance3D", false):
		bar.material_override = _material
	_refresh()


func _process(delta: float) -> void:
	var changed := false
	while _working.size() < connections and not queue.is_empty():
		var req: Request = queue.pop_front()
		var time := write_time if req.payload.get("type") == "POST" else read_time
		_working.append({"request": req, "left": time})
		changed = true
	for i in range(_working.size() - 1, -1, -1):
		_working[i].left -= delta
		if _working[i].left <= 0.0:
			var req: Request = _working[i].request
			_working.remove_at(i)
			_answer(req)
			changed = true
	if changed:
		_refresh()


func receive(req: Request) -> void:
	in_flight -= 1
	if queue.size() >= max_queue:
		dropped += 1
		request_dropped.emit(self, req.payload)
		req.queue_free()
	else:
		req.park()
		queue.append(req)
	_refresh()


func display_name() -> String:
	return title


func current_load() -> int:
	return in_flight + queue.size() + _working.size()


func _answer(req: Request) -> void:
	var key = req.payload.get("key")
	if req.payload.get("type") == "POST":
		writes += 1
		if key != null:
			stored_keys[key] = true
		req.respond()
	else:
		reads += 1
		req.respond(key != null and key not in stored_keys)


func _refresh() -> void:
	# Glow brighter as the queue fills
	var load := float(queue.size()) / max_queue
	_material.albedo_color = accent.lerp(Color.WHITE, load * 0.5)
	_material.emission = accent * (0.3 + load)
	_label.text = title + "\nqueue %d/%d   working %d/%d\nreads %d   writes %d   dropped %d" % [
		queue.size(), max_queue, _working.size(), connections, reads, writes, dropped,
	]
