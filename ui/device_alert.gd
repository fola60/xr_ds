class_name DeviceAlert
extends Node3D

const GRID := Vector2i(72, 11)
const CELL := 0.009
const FLASH := 0.6
const GAP := 0.05

var device: Device
var _view := _View.new()
var _quad := CanvasQuad.new()
var _text := ""
var _color := Color.WHITE
var _lit := false

func _ready() -> void:
	add_child(_quad)
	_quad.setup(_view, GRID * PixelUI.DOT, Vector2(GRID) * CELL, true, true)
	_quad.visible = false


func _process(_delta: float) -> void:
	var alert := device.alert()
	var text: String = alert[0] if not alert.is_empty() else ""
	var color: Color = alert[1] if not alert.is_empty() else Color.WHITE
	if text != _text or color != _color:
		var started_boot := text.begins_with("Starting") and not _text.begins_with("Starting")
		_text = text
		_color = color
		_view.text = text
		_view.color = color
		_view.queue_redraw()
		if started_boot:
			Sfx.play(&"menu_open", global_position)
	if _text.is_empty():
		_lit = false
		_quad.visible = false
		return
	if _color == PartVisuals.RED:
		var lit := fmod(GameState.clock, FLASH) < FLASH * 0.6
		if lit and not _lit:
			Sfx.play(&"beep", global_position)
		_lit = lit
		_quad.visible = lit
	else:
		_lit = true
		_quad.visible = true


class _View extends Control:
	var text := ""
	var color := Color.WHITE

	func _draw() -> void:
		if text.is_empty():
			return
		var width := mini(PixelUI.width(text) + 6, GRID.x)
		var left := (GRID.x - width) / 2
		PixelUI.box(self, Rect2i(left, 0, width, GRID.y), color, Color(0, 0, 0, 0.45))
		PixelUI.text_centered(self, text, Vector2(GRID.x / 2.0, 3), 1, color)
