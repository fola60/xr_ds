class_name MoveHandle
extends PressableSurface

const SIZE := 0.14
const PIXELS := 128

var placeable: Placeable

var _view := _View.new()


func _ready() -> void:
	basis = Basis(Vector3.RIGHT, -PI / 2.0)
	setup(Vector2(SIZE, SIZE), Vector2(PIXELS, PIXELS))
	set_enabled(true)
	var quad := CanvasQuad.new()
	add_child(quad)
	quad.setup(_view, Vector2i(PIXELS, PIXELS), Vector2(SIZE, SIZE))
	hovered.connect(func(_at: Vector2) -> void: _view.hover())


func press(point: Vector3) -> void:
	super(point)
	_view.active = true
	placeable.begin_drag()


func drag(from: Vector3, dir: Vector3) -> void:
	placeable.drag(from, dir)


func end_drag() -> void:
	_view.active = false
	placeable.end_drag()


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
		draw_circle(center, radius, Color(0.1, 0.11, 0.13, 0.85 if lit else 0.55))
		var line := Color(0.5, 0.85, 1.0) if lit else Color(1, 1, 1, 0.5)
		draw_arc(center, radius, 0.0, TAU, 48, line, 4.0, true)
		for i in 4:
			var dir := Vector2.from_angle(i * PI / 2.0)
			var side := dir.orthogonal()
			var tip := center + dir * radius * 0.72
			var back := center + dir * radius * 0.42
			draw_colored_polygon(PackedVector2Array([tip, back + side * radius * 0.18, back - side * radius * 0.18]), line)
			draw_line(center, back, line, 5.0)
