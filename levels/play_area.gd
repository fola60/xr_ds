class_name PlayArea
extends Node3D
## waits for tracked head height then aligns the play space and runs the room planner

signal placed

const MIN_HEAD_HEIGHT := 0.5
const WAIT_LIMIT := 2.0

@export var player: Player

var planner := RoomPlanner.new()

var _waiting := false
var _waited := 0.0


func _ready() -> void:
	add_child(planner)
	if XRMode.is_xr:
		GameInput.recenter_requested.connect(_recenter)
		_wait_for_head()


func _process(delta: float) -> void:
	if not _waiting:
		return
	_waited += delta
	if player.get_head().global_position.y > MIN_HEAD_HEIGHT or _waited > WAIT_LIMIT:
		_waiting = false
		place()


func place() -> void:
	var feet := player.get_head().global_position
	feet.y = 0.0
	global_transform = Transform3D(Basis.looking_at(player.get_forward(), Vector3.UP), feet)
	planner.plan()
	placed.emit()


func _recenter() -> void:
	XRMode.room_fixtures.clear()
	XRMode.manual_fixtures.clear()
	for item: Placeable in get_tree().get_nodes_in_group(&"placeables"):
		if item.body is UserDoor or item.body is Store:
			item.pinned = false
	_wait_for_head()


func _wait_for_head() -> void:
	_waiting = true
	_waited = 0.0
