class_name DevicePanel
extends Node3D
## A device's screen, hovering above it and turning to face the player.

const WIDTH := 0.3
const ABOVE := 0.17

var device: Device

var _view := DevicePanelView.new()
var _quad := CanvasQuad.new()
var _surface := PressableSurface.new()
var _grid := Vector2i.ZERO
var _alert := DeviceAlert.new()
var _height := 0.0
var _top := 0.0


func _init(of: Device) -> void:
	device = of


func _ready() -> void:
	top_level = true
	_view.open(device)
	_grid = _view.grid()
	add_child(_quad)
	_quad.setup(_view, _grid * PixelUI.DOT, _meters(), false, true)
	add_child(_surface)
	_surface.setup(_meters(), Vector2(_grid * PixelUI.DOT))
	_surface.solid_at = _view.button_at
	_surface.pressed.connect(_view.press)
	_surface.hovered.connect(_view.hover)
	_surface.set_enabled(true)
	_alert.device = device
	add_child(_alert)
	_fit()
	_top = _top_of(device)


func _meters() -> Vector2:
	return Vector2(WIDTH, WIDTH * _grid.y / _grid.x)


func _fit() -> void:
	_height = _meters().y
	_alert.position.y = _height / 2.0 + DeviceAlert.GAP


func _process(_delta: float) -> void:
	if _view.grid() != _grid:
		_grid = _view.grid()
		_quad.resize(_grid * PixelUI.DOT, _meters())
		_surface.resize(_meters(), Vector2(_grid * PixelUI.DOT))
		_fit()
		_view.queue_redraw()
	var camera := get_viewport().get_camera_3d()
	global_position = device.to_global(Vector3(0.0, _top, 0.0)) + Vector3.UP * (ABOVE + _height / 2.0)
	if camera == null:
		return
	var face := camera.global_position
	face.y = maxf(face.y, global_position.y)
	if face.distance_to(global_position) > 0.01:
		look_at(face, Vector3.UP, true)


## The highest point of the device's model, in its own space.
static func _top_of(body: Node3D) -> float:
	var top := -INF
	var inverse := body.global_transform.affine_inverse()
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if _is_model(mesh, body):
			top = maxf(top, (inverse * mesh.global_transform * mesh.get_aabb()).end.y)
	return top if top > -INF else 0.0


static func _is_model(node: Node, body: Node) -> bool:
	var n := node
	while n and n != body:
		if n is CanvasQuad or n is Holdable or n is Node3D and (n as Node3D).top_level or n is ServerPreview:
			return false
		n = n.get_parent()
	return true
