class_name WirePort
extends DragSurface

const SIZE := 0.1
const PIXELS := 96

var wiring: Wiring
var source: Node3D

var _view := _View.new()
var _cable: MeshInstance3D
var _target: Device
var _end := Vector3.ZERO


func _ready() -> void:
	basis = Basis(Vector3.RIGHT, -PI / 2.0)
	setup(Vector2(SIZE, SIZE), Vector2(PIXELS, PIXELS))
	set_enabled(true)
	var quad := CanvasQuad.new()
	add_child(quad)
	quad.setup(_view, Vector2i(PIXELS, PIXELS), Vector2(SIZE, SIZE))
	hovered.connect(func(_at: Vector2) -> void: _view.hover())
	_cable = wiring.cable()
	_cable.visible = false


func _exit_tree() -> void:
	if is_instance_valid(_cable):
		_cable.queue_free()


func set_shown(shown: bool) -> void:
	if shown != visible:
		visible = shown
		set_enabled(shown)


func press(point: Vector3) -> void:
	super(point)
	_view.active = true
	_end = global_position


func drag(from: Vector3, dir: Vector3) -> void:
	_target = wiring.pick(source, from, dir)
	if _target:
		_end = _target.global_position
	elif dir.y < -0.01:
		_end = from + dir * (-from.y / dir.y)
	Wiring.place(_cable, global_position, _end, Wiring.VALID if _target else Wiring.LOOSE)


func end_drag() -> void:
	_view.active = false
	_cable.visible = false
	if _target:
		wiring.link(source, _target)
	_target = null


func drag_point() -> Vector3:
	return _end


class _View extends Control:
	var active := false
	var _hover_frames := 99

	func hover() -> void:
		_hover_frames = 0

	func _process(_delta: float) -> void:
		_hover_frames += 1
		queue_redraw()

	func _draw() -> void:
		var lit := active or _hover_frames < 3
		var center := size / 2.0
		var radius := size.x / 2.0 - 4.0
		var line := Color(1.0, 0.75, 0.3) if lit else Color(1.0, 0.85, 0.6, 0.6)
		draw_circle(center, radius, Color(0.1, 0.11, 0.13, 0.85 if lit else 0.55))
		draw_arc(center, radius, 0.0, TAU, 40, line, 4.0, true)
		draw_circle(center, radius * 0.28, line)
		draw_line(center, center + Vector2(radius * 0.7, 0), line, 6.0)
