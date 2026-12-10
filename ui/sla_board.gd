class_name SlaBoard
extends Node3D

const GRID := Vector2i(80, 118)
const CELL := 0.005
const CENTER_HEIGHT := 0.8
const REDRAW := 0.1
const TITLE: Array[String] = ["Service", "Level", "Agreement"]

var _view := _View.new()
var _quad := CanvasQuad.new()
var _wait := 0.0


func _ready() -> void:
	_quad.position.y = CENTER_HEIGHT
	add_child(_quad)
	_quad.setup(_view, GRID * PixelUI.DOT, Vector2(GRID) * CELL)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = REDRAW
		_view.queue_redraw()
		_quad.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


class _View extends Control:
	func _draw() -> void:
		var level := get_tree().current_scene as Level
		if level:
			PixelUI.text_centered(self, LevelMenu.clock(level.time_left), Vector2(GRID.x / 2.0, 104), 2, Color.WHITE)
		for i in TITLE.size():
			PixelUI.text_centered(self, TITLE[i], Vector2(GRID.x / 2.0, 1 + i * 13), 2, Color.WHITE)
		for i in GameState.PERCENTILES.size():
			var p: int = GameState.PERCENTILES[i]
			var y := 44 + i * 11
			var health := 1.0 - clampf(GameState.failing[p] / GameState.TUBE, 0.0, 1.0)
			var color := PartVisuals.RED.lerp(PartVisuals.AMBER, minf(health * 2.0, 1.0)).lerp(PartVisuals.GREEN, maxf(health * 2.0 - 1.0, 0.0))
			PixelUI.text(self, "P%d" % p, Vector2(1, y + 1), 1, Color.WHITE)
			var bar := Rect2i(13, y - 1, 44, 9)
			PixelUI.box(self, bar, Color(color, 0.9))
			var width := roundi((bar.size.x - 4) * health)
			if width > 0:
				PixelUI.cells(self, bar.position.x + 2, bar.position.y + 2, width, bar.size.y - 4, color)
			var value: float = GameState.percentiles[p]
			var on_target: bool = value <= GameState.sla_targets[p]
			PixelUI.text(self, _seconds(value), Vector2(bar.end.x + 3, y + 1), 1, PartVisuals.GREEN if on_target else PartVisuals.RED)


	func _seconds(value: float) -> String:
		if is_inf(value):
			return "FAIL"
		return "%.2fs" % value if value < 10.0 else "%.1fs" % minf(value, 99.9)
