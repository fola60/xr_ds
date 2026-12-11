class_name Database
extends Device
## Shared data for every server connected to it. 

@export var title := "Database"
@export var help := "Stores shared user data so all connected servers stay in sync. When it gets busy, requests wait in server memory."
@export var accent := Color(0.62, 0.45, 1.0)
@export var read_time := 0.6 ## Seconds per GET.
@export var write_time := 0.3 ## Seconds per POST; they carry a payload in.
@export var connections := 2 ## Requests it works on at once.
@export var max_queue := 16 ## Requests that can wait before new ones are dropped.
@export var storage := 500 ## Users' data it can hold.
@export var cost_per_minute := 180

var queue: Array[Request] = []
var stored_keys := {}
var reads := 0
var writes := 0
var dropped := 0

var _working: Array[Dictionary] = [] ## {"request": Request, "left": seconds}.
var _material := StandardMaterial3D.new()

@onready var _discs: Node3D = $Discs


func _ready() -> void:
	for key in Request.KEY_COUNT:
		stored_keys[key] = 0
	_material.emission_enabled = true
	for bar: MeshInstance3D in _discs.find_children("Bar*", "MeshInstance3D", false):
		bar.material_override = _material
	_refresh()


func _process(delta: float) -> void:
	var changed := false
	for i in range(queue.size() - 1, -1, -1):
		var req: Request = queue[i]
		if not is_instance_valid(req):
			queue.remove_at(i)
			changed = true
		elif req.is_expired():
			queue.remove_at(i)
			dropped += 1
			request_dropped.emit(self, req.payload)
			req.queue_free()
			changed = true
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


func drop_alert() -> String:
	return "Queue full"


func drop_cause() -> Array:
	return ["%s could not keep up" % short_name(), "Every server waits on the database. A Big Database or a cache takes load off it."]


func display_name() -> String:
	return title


func upkeep() -> int:
	return cost_per_minute


func help_text() -> String:
	return help


func current_load() -> int:
	return in_flight + queue.size() + _working.size()


func _answer(req: Request) -> void:
	var key = req.payload.get("key")
	if req.payload.get("type") == "POST":
		var fits: bool = key == null or key in stored_keys or stored_keys.size() < storage
		if fits:
			writes += 1
			if key != null:
				var version: int = int(GameState.key_versions.get(key, 0)) + 1
				GameState.key_versions[key] = version
				stored_keys[key] = version
		if req.payload.get("background", false):
			req.queue_free()
		else:
			req.respond(not fits)
	else:
		reads += 1
		var latest: int = int(GameState.key_versions.get(key, 0))
		var stale: bool = key != null and (key not in stored_keys or int(stored_keys[key]) < latest)
		if stale:
			GameState.note(["Servers read stale data from separate databases", "Connect all servers to the same shared database."])
		req.respond(stale)


func _refresh() -> void:
	# Glow brighter as the queue fills
	var load := float(queue.size()) / max_queue
	_material.albedo_color = accent.lerp(Color.WHITE, load * 0.5)
	_material.emission = accent * (0.3 + load)


func working() -> int:
	return _working.size()
