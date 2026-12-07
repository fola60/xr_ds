class_name FloatingPanel
extends Node3D

@export var player: Player
@export var distance := 2.5
@export var height := 0.0
@export var angle := 0.0
@export var follow_after := 35.0
@export var follow_speed := 3.0

var _yaw := NAN
var _following := false

@onready var _mount := get_node_or_null(^"WallMount") as WallMount


func _ready() -> void:
	if XRMode.is_xr:
		top_level = true
	else:
		set_process(false)


func _process(delta: float) -> void:
	if _mount and _mount.is_mounted:
		return
	var forward := player.get_forward()
	var head_yaw := atan2(-forward.x, -forward.z)
	if is_nan(_yaw):
		_yaw = head_yaw
	var diff := wrapf(head_yaw - _yaw, -PI, PI)
	if absf(diff) > deg_to_rad(follow_after):
		_following = true
	if _following:
		_yaw += diff * minf(1.0, follow_speed * delta)
		_following = absf(diff) > deg_to_rad(2.0)

	var yaw := _yaw + deg_to_rad(angle)
	var head := player.get_head().global_position
	global_position = Vector3(head.x, head.y + height, head.z) + Vector3(-sin(yaw), 0.0, -cos(yaw)) * distance
	look_at(Vector3(head.x, global_position.y, head.z), Vector3.UP, true)
