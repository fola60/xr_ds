class_name Device
extends Node3D
## Base class for anything requests can be sent to
## Devices connect to the devices they forward requests to.

signal connections_changed
signal request_dropped(device: Device, payload: Dictionary)

const ALERT_HOLD := 1.5 ## Seconds a drop keeps the warning showing.
const POP_GAP := 0.12

@export var downstream: Array[Device] = [] ## Devices this one can forward requests to.

var in_flight := 0 ## Requests sent here that haven't arrived yet.
var last_drop := -INF
var purchased := false


func _init() -> void:
	request_dropped.connect(_on_dropped)


func _enter_tree() -> void:
	add_to_group("devices")


func connect_to(other: Device) -> void:
	if other != self and other not in downstream:
		downstream.append(other)
		connections_changed.emit()


func disconnect_from(other: Device) -> void:
	if other in downstream:
		downstream.erase(other)
		connections_changed.emit()


func display_name() -> String:
	return String(name)


## Coins per minute it costs to keep running.
func upkeep() -> int:
	return 0


func panel_settings() -> Array[DeviceSetting]:
	return []


func help_text() -> String:
	return ""


func short_name() -> String:
	return display_name().get_slice("\n", 0)


## What the warning above this device says, as [text, colour], or empty when all is well.
func alert() -> Array:
	return [drop_alert(), PartVisuals.RED] if GameState.clock - last_drop < ALERT_HOLD else []


func drop_alert() -> String:
	return "Dropping"


## Why a request was just dropped here, as [what happened, hint].
func drop_cause() -> Array:
	return ["%s dropped requests" % short_name(), ""]


func _on_dropped(_device: Device, _payload: Dictionary) -> void:
	if GameState.clock - last_drop > POP_GAP:
		DropPop.at(self)
	last_drop = GameState.clock
	GameState.note(drop_cause())


func entry_point(_request: Request) -> Vector3:
	return global_position


## Called by a request when it arrives. Subclasses decide what happens to it.
func receive(request: Request) -> void:
	push_error("%s can't handle requests" % name)
	request.queue_free()


## Sends a request to a device. It travels there from wherever it is now.
## Static so non-devices (like the client) can use it too: Device.send(req, server).
static func send(request: Request, to: Device) -> void:
	request.resume() # In case it was parked in a queue.
	request.target = to
	to.in_flight += 1
