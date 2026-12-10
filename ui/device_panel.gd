class_name DevicePanel
extends Node3D

const PIXELS := Vector2i(640, 464)
const WIDTH := 0.6
const ABOVE := 0.14

var device: Device

var _view := DevicePanelView.new()
var _surface := PressableSurface.new()
var _tween: Tween


func _ready() -> void:
	top_level = true
	var meters := Vector2(WIDTH, WIDTH * PIXELS.y / PIXELS.x)
	var quad := CanvasQuad.new()
	add_child(quad)
	quad.setup(_view, PIXELS, meters)
	add_child(_surface)
	_surface.setup(meters, Vector2(PIXELS))
	_surface.pressed.connect(_view.press)
	_surface.hovered.connect(_view.hover)
	close()


func open(next: Device, head: Vector3) -> void:
	device = next
	_view.open(device)
	_place(head)
	visible = true
	_surface.set_enabled(true)
	if _tween:
		_tween.kill()
	scale = Vector3.ONE * 0.7
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector3.ONE, 0.18)


func close() -> void:
	device = null
	_view.open(null)
	visible = false
	_surface.set_enabled(false)


func follow(head: Vector3) -> void:
	if device and is_instance_valid(device):
		_place(head)


func _place(head: Vector3) -> void:
	var label := device.get_node_or_null("Label3D") as Node3D
	var top := label.global_position.y if label else device.global_position.y + 0.3
	var height := WIDTH * PIXELS.y / PIXELS.x
	global_position = Vector3(device.global_position.x, top + ABOVE + height / 2.0, device.global_position.z)
	var face := head
	face.y = maxf(head.y, global_position.y)
	look_at(face, Vector3.UP, true)
