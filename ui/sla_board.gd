class_name SlaBoard
extends Node3D

const GRID := Vector2i(104, 118)
const CELL := 0.0044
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
	var help := HelpButton.new("SLA Board", "Shows how fast your system answers requests. 50th percentile is the median answer time and 99th percentile is the slowest. Faster answers earn more coins.", false, Vector3(0.0, 0.16, 0.02))
	help.position = Vector3(GRID.x * CELL * 0.45, CENTER_HEIGHT + GRID.y * CELL * 0.5 + 0.02, 0.01)
	add_child(help)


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
			PixelUI.text_centered(self, level.clock_text(), Vector2(GRID.x / 2.0, 104), 2, level.clock_color())
		for i in TITLE.size():
			PixelUI.text_centered(self, TITLE[i], Vector2(GRID.x / 2.0, 1 + i * 10), 2, Color.WHITE)
		for i in GameState.PERCENTILES.size():
			var p: int = GameState.PERCENTILES[i]
			var y := 35 + i * 13
			var health := 1.0 - clampf(GameState.percentiles[p] / (GameState.sla_targets[p] * 2.0), 0.0, 1.0)
			var color := PartVisuals.RED.lerp(PartVisuals.AMBER, minf(health * 2.0, 1.0)).lerp(PartVisuals.GREEN, maxf(health * 2.0 - 1.0, 0.0))
			PixelUI.text(self, "%dth Percentile" % p, Vector2(2, y), 1, Color.WHITE)
			var value: float = GameState.percentiles[p]
			var on_target: bool = value <= GameState.sla_targets[p]
			var sec := _seconds(value)
			PixelUI.text(self, sec, Vector2(GRID.x - 2 - PixelUI.width(sec), y), 1, PartVisuals.GREEN if on_target else PartVisuals.RED)
			var bar := Rect2i(2, y + 6, GRID.x - 4, 5)
			PixelUI.box(self, bar, Color(color, 0.9))
			var width := roundi((bar.size.x - 2) * health)
			if width > 0:
				PixelUI.cells(self, bar.position.x + 1, bar.position.y + 1, width, bar.size.y - 2, color)


	func _seconds(value: float) -> String:
		if is_inf(value):
			return "FAIL"
		return "%.2fs" % value if value < 10.0 else "%.1fs" % minf(value, 99.9)
