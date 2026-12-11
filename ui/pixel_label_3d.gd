class_name PixelLabel3D
extends Node3D
## Lightweight 3D pixel-font label rendered on demand via CanvasQuad.

const PAD := 2
const LINE_GAP := 2

@export var text := "":
	set(value):
		if text == value:
			return
		text = value
		_refresh()

@export var color := Color.WHITE:
	set(value):
		if color == value:
			return
		color = value
		_refresh()

@export var cell_size := 0.005
@export var text_scale := 1
@export var billboard := false
@export var top_aligned := false

var _view := _View.new()
var _quad := CanvasQuad.new()
var _grid := Vector2i.ZERO
var _ready_done := false


func _ready() -> void:
	_ready_done = true
	add_child(_quad)
	_grid = _measure()
	_view.text = text
	_view.color = color
	_view.text_scale = text_scale
	_view.grid = _grid
	_quad.setup(_view, _grid * PixelUI.DOT, _meters(), billboard, true)
	_align()


func _refresh() -> void:
	if not _ready_done:
		return
	var next := _measure()
	_view.text = text
	_view.color = color
	_view.text_scale = text_scale
	_view.grid = next
	if next != _grid:
		_grid = next
		_quad.resize(_grid * PixelUI.DOT, _meters())
		_align()
	_view.queue_redraw()


func _measure() -> Vector2i:
	var lines := text.split("\n")
	var w := 4
	for line in lines:
		if not line.is_empty():
			w = maxi(w, PixelUI.width(line, text_scale))
	var line_h := 5 * text_scale
	var h := maxi(line_h, lines.size() * line_h + maxi(0, lines.size() - 1) * LINE_GAP * text_scale)
	return Vector2i(w + PAD * 2, h + PAD * 2)


func _meters() -> Vector2:
	return Vector2(_grid) * cell_size


func _align() -> void:
	_quad.position.y = -_meters().y * 0.5 if top_aligned else 0.0


class _View extends Control:
	var text := ""
	var color := Color.WHITE
	var text_scale := 1
	var grid := Vector2i(8, 8)

	func _draw() -> void:
		if text.is_empty():
			return
		var lines := text.split("\n")
		var step := (5 + LINE_GAP) * text_scale
		var y := PAD
		for line in lines:
			if not line.is_empty():
				PixelUI.text_centered(self, line, Vector2(grid.x / 2.0, y), text_scale, color)
			y += step
