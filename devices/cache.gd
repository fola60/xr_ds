class_name Cache
extends Device
## In-memory LRU read cache placed between servers and a Database; serves hot GETs in hit_time and forwards misses/POSTs.

@export var capacity := 40
@export var hit_time := 0.03

var hits := 0
var misses := 0
var dropped := 0

var _keys: Array = []
var _working: Array[Dictionary] = []


func _process(delta: float) -> void:
	for i in range(_working.size() - 1, -1, -1):
		_working[i].left -= delta
		if _working[i].left <= 0.0:
			var req: Request = _working[i].request
			_working.remove_at(i)
			req.respond()


func receive(req: Request) -> void:
	in_flight -= 1
	var key = req.payload.get("key")
	if req.payload.get("type") == "GET" and key in _keys:
		hits += 1
		_remember(key)
		req.park()
		_working.append({"request": req, "left": hit_time})
	else:
		if req.payload.get("type") == "GET":
			misses += 1
		_remember(key)
		var db := database()
		if db:
			Device.send(req, db)
		else:
			dropped += 1
			request_dropped.emit(self, req.payload)
			req.queue_free()


func database() -> Database:
	for d in downstream:
		if is_instance_valid(d) and d is Database:
			return d
	return null


func hit_rate() -> float:
	return float(hits) / maxi(1, hits + misses)


func drop_alert() -> String:
	return "No database"


func drop_cause() -> Array:
	return ["%s had no database behind it" % short_name(), "Connect the cache to a database."]


func display_name() -> String:
	return "Cache"


func upkeep() -> int:
	return 120


func help_text() -> String:
	return "Place between your servers and a Database. It remembers popular data for quick replies, while new or rare requests still go to the Database."


func _remember(key) -> void:
	_keys.erase(key)
	_keys.append(key)
	if _keys.size() > capacity:
		_keys.pop_front()

