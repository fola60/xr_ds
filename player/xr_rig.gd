extends XROrigin3D
## sets up quest controllers and requests meta scene anchors for room layout

const SCENE_ANCHOR := preload("res://player/scene_anchor.tscn")
const SCENE_PERMISSION := "com.oculus.permission.USE_SCENE"

var _scene_manager: Node


func _ready() -> void:
	GameInput.add_controller($LeftController)
	GameInput.add_controller($RightController)
	_scan_room()


func get_head() -> Node3D:
	return $XRCamera3D


func _scan_room() -> void:
	if not ClassDB.class_exists(&"OpenXRFbSceneManager"):
		return
	_scene_manager = ClassDB.instantiate(&"OpenXRFbSceneManager")
	_scene_manager.set(&"default_scene", SCENE_ANCHOR)
	_scene_manager.set(&"auto_create", false)
	add_child(_scene_manager)
	_scene_manager.connect(&"openxr_fb_scene_data_missing", _on_scene_data_missing)
	_scene_manager.connect(&"openxr_fb_scene_capture_completed", _on_scene_capture_completed)
	if OS.get_name() == "Android" and not OS.request_permission(SCENE_PERMISSION):
		var result: Array = [""]
		while result[0] != SCENE_PERMISSION:
			result = await get_tree().on_request_permissions_result
		if not result[1]:
			return
	var openxr := XRMode.interface as OpenXRInterface
	if openxr.get_session_state() < OpenXRInterface.SESSION_STATE_READY:
		await openxr.session_begun
	_scene_manager.call(&"create_scene_anchors")


func _on_scene_data_missing() -> void:
	_scene_manager.call(&"request_scene_capture")


func _on_scene_capture_completed(success: bool) -> void:
	if not success:
		return
	if _scene_manager.call(&"are_scene_anchors_created"):
		_scene_manager.call(&"remove_scene_anchors")
	_scene_manager.call(&"create_scene_anchors")
