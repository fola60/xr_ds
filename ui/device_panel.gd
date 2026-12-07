class_name DevicePanel
extends Node3D

const PIXELS := Vector2i(640, 410)
const WIDTH := 0.85
const SIDE := 0.55
const TOWARD := 0.2
const BELOW_HEAD := 0.1
const MIN_HEIGHT := 1.2
const MAX_HEIGHT := 1.9
const REPLACE_AFTER := 0.6

var device: Device

var _view := DevicePanelView.new()
var _surface := PressableSurface.new()
var _placed_for := Vector3.ZERO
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
	var moved := head - _placed_for
	moved.y = 0.0
	if moved.length() > REPLACE_AFTER:
		_place(head)


func _place(head: Vector3) -> void:
	_placed_for = head
	var target := device.global_position
	var dir := target - head
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var spot := target + dir.cross(Vector3.UP) * SIDE - dir * TOWARD
	spot.y = clampf(head.y - BELOW_HEAD, MIN_HEIGHT, MAX_HEIGHT)
	global_position = spot
	look_at(head, Vector3.UP, true)
