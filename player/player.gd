class_name Player
extends Node3D

const XR_RIG := preload("res://player/xr_rig.tscn")
const DESKTOP := preload("res://player/desktop_player.tscn")

var rig: Node3D


func _ready() -> void:
	_ensure_rig()
	add_child(FocusTracker.new())
	add_child(Watch.new())


func get_head() -> Node3D:
	_ensure_rig()
	return rig.get_head()


func get_forward() -> Vector3:
	var forward := -get_head().global_basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD


func _ensure_rig() -> void:
	if rig == null:
		rig = (XR_RIG if XRMode.is_xr else DESKTOP).instantiate()
		add_child(rig)
