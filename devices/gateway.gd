class_name Gateway
extends Device

enum Retry { INSTANT, BACKOFF }

const INSTANT_RETRY := 0.2
const BACKOFF_BASE := 1.5
const LIMIT_SHARE := 0.85
const RETRY_BUDGET := 0.1

@export var retry := Retry.INSTANT
@export var limiting := false
@export var show_retry := true
@export var show_limit := true

var forwarded := 0
var rejected := 0
var dropped := 0

var _tokens := 0.0
var _retry_tokens := 0.0

@onready var _label: Label3D = $Label3D


func _ready() -> void:
	_refresh()


func _process(delta: float) -> void:
	var limit := limit_rate()
	_tokens = minf(_tokens + limit * delta, maxf(limit, 1.0))


func receive(req: Request) -> void:
	in_flight -= 1
	var to := target()
	if to == null:
		dropped += 1
		request_dropped.emit(self, req.payload)
		req.queue_free()
	elif limiting and _tokens < 1.0:
		rejected += 1
		req.reject()
	else:
		_tokens -= 1.0
		forwarded += 1
		if req.payload.get("attempt", 0) == 0:
			_retry_tokens = minf(_retry_tokens + RETRY_BUDGET, 5.0)
		send(req, to)
	_refresh()


func target() -> Device:
	for d in downstream:
		if is_instance_valid(d):
			return d
	return null


func limit_rate() -> float:
	var to := target()
	var total := 0.0
	var behind: Array = to.downstream if to is LoadBalancer else [to]
	for d in behind:
		if is_instance_valid(d) and d is Server and d.alive:
			total += d.capacity()
	return total * LIMIT_SHARE


func retry_delay(attempt: int) -> float:
	if retry == Retry.INSTANT:
		return INSTANT_RETRY
	if _retry_tokens < 1.0:
		return -1.0
	_retry_tokens -= 1.0
	return BACKOFF_BASE * pow(2.0, attempt - 1) * randf_range(0.5, 1.5)


func display_name() -> String:
	return "Gateway"


func panel_settings() -> Array[DeviceSetting]:
	var settings: Array[DeviceSetting] = []
	if show_retry:
		settings.append(DeviceSetting.choice([&"instant_retry", &"backoff"], func() -> int: return retry, func(i: int) -> void: retry = i as Retry))
	if show_limit:
		settings.append(DeviceSetting.toggle(&"limit", func() -> bool: return limiting, func(on: bool) -> void: limiting = on))
	return settings


func _refresh() -> void:
	_label.text = "Gateway\n%s%s\nrejected %d" % [
		"backoff" if retry == Retry.BACKOFF else "instant retry",
		", limit %.1f/s" % limit_rate() if limiting else "",
		rejected,
	]
