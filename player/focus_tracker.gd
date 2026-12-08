class_name FocusTracker
extends Node

const OPEN_DISTANCE := 0.5
const CLOSE_DISTANCE := 0.6
const OPEN_ANGLE := 30.0
const CLOSE_ANGLE := 45.0
const DWELL := 0.3

var focused: Device

var _candidate: Device
var _dwell := 0.0
var _panel := DevicePanel.new()

@onready var _player: Player = get_parent()


func _ready() -> void:
	add_child(_panel)


func _process(delta: float) -> void:
	var head := _player.get_head()
	if _holding() or (focused and not is_instance_valid(focused)):
		_close()
		return
	if focused:
		if _keeps_focus(head):
			_panel.follow(head.global_position)
		else:
			_close()
		return
	var best := _best(head)
	if best != _candidate:
		_candidate = best
		_dwell = 0.0
	if _candidate:
		_dwell += delta
		if _dwell >= DWELL:
			focused = _candidate
			_panel.open(focused, head.global_position)


func _best(head: Node3D) -> Device:
	var best: Device = null
	var best_angle := deg_to_rad(OPEN_ANGLE)
	for device: Device in get_tree().get_nodes_in_group(&"devices"):
		if _distance(head, device) > OPEN_DISTANCE:
			continue
		var angle := _angle(head, device.global_position)
		if angle < best_angle:
			best = device
			best_angle = angle
	return best


func _keeps_focus(head: Node3D) -> bool:
	if _distance(head, focused) > CLOSE_DISTANCE:
		return false
	var limit := deg_to_rad(CLOSE_ANGLE)
	return _angle(head, focused.global_position) < limit or _angle(head, _panel.global_position) < limit


func _angle(head: Node3D, point: Vector3) -> float:
	return (-head.global_basis.z).angle_to(point - head.global_position)


func _distance(head: Node3D, device: Device) -> float:
	var offset := device.global_position - head.global_position
	offset.y = 0.0
	return offset.length()


func _holding() -> bool:
	for holder: Holder in get_tree().get_nodes_in_group(&"holders"):
		if holder.held:
			return true
	return false


func _close() -> void:
	focused = null
	_candidate = null
	_dwell = 0.0
	if _panel.visible:
		_panel.close()
