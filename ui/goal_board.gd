class_name GoalBoard
extends Node3D

const GRID := Vector2i(80, 118)
const CELL := 0.005
const CENTER_HEIGHT := 0.8
const SIDE := 0.48
const REDRAW := 0.1
const TEXT_WIDTH := 68

var level: Level

var _view := _View.new()
var _quad := CanvasQuad.new()
var _wait := 0.0


func _init(for_level: Level) -> void:
	level = for_level
	_view.level = for_level


func _ready() -> void:
	_quad.position = Vector3(SIDE, CENTER_HEIGHT, 0.0)
	add_child(_quad)
	_quad.setup(_view, GRID * PixelUI.DOT, Vector2(GRID) * CELL)
	var help := HelpButton.new("Goals & Users", "Finish all goals before the timer ends. Watch the Users bar at the bottom - dropped or very slow (over 99th percentile) requests make users unhappy, and hitting zero ends the run.", false, Vector3(0.0, 0.16, 0.02))
	help.position = Vector3(SIDE + GRID.x * CELL * 0.45, CENTER_HEIGHT + GRID.y * CELL * 0.5 + 0.02, 0.01)
	add_child(help)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = REDRAW
		_view.queue_redraw()
		_quad.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


class _View extends Control:
	var level: Level

	func _draw() -> void:
		if level is Endless:
			_draw_run(level)
		else:
			_draw_goals()
		var happy := GameState.happiness / GameState.HAPPY
		var mood := PartVisuals.RED.lerp(PartVisuals.AMBER, minf(happy * 2.0, 1.0)).lerp(PartVisuals.GREEN, maxf(happy * 2.0 - 1.0, 0.0))
		PixelUI.text(self, "Users", Vector2(1, GRID.y - 10), 1, Color.WHITE)
		var bar := Rect2i(25, GRID.y - 12, 54, 9)
		PixelUI.box(self, bar, Color(mood, 0.9))
		var width := roundi((bar.size.x - 4) * happy)
		if width > 0:
			PixelUI.cells(self, bar.position.x + 2, bar.position.y + 2, width, bar.size.y - 4, mood)


	func _draw_goals() -> void:
		PixelUI.text_centered(self, "Goals", Vector2(GRID.x / 2.0, 1), 2, Color.WHITE)
		var y := 16
		for goal in level.goals:
			var color := PartVisuals.GREEN if goal.done else Color.WHITE
			PixelUI.box(self, Rect2i(1, y, 7, 7), color)
			if goal.done:
				PixelUI.icon(self, &"tick", Vector2(4.5, y + 3.5), 1, color)
			for line in _wrap(goal.text):
				PixelUI.text(self, line, Vector2(11, y + 1), 1, color)
				y += 8
			if not goal.progress().is_empty():
				for line in _wrap(goal.progress()):
					PixelUI.text(self, line, Vector2(11, y + 1), 1, PixelUI.DIM)
					y += 8
			y += 3


	func _draw_run(run: Endless) -> void:
		var upcoming: Dictionary = {} if run.events.is_empty() else run.events[0]
		var number := run.wave if run.active else run.wave + 1
		PixelUI.text(self, "Wave %d" % number, Vector2(1, 1), 2, Color.WHITE)
		if run.active:
			PixelUI.text(self, run.wave_name(), Vector2(1, 14), 1, PartVisuals.AMBER)
			PixelUI.text(self, "Under way", Vector2(1, 22), 1, PixelUI.DIM)
		elif not upcoming.is_empty():
			PixelUI.text(self, upcoming.text, Vector2(1, 14), 1, Color.WHITE)
			PixelUI.text(self, "In %s" % LevelMenu.clock(upcoming.wait), Vector2(1, 22), 1, PixelUI.DIM)
		PixelUI.text(self, "Survived", Vector2(1, 34), 1, PixelUI.DIM)
		PixelUI.text(self, LevelMenu.clock(run.survived), Vector2(1, 41), 2, Color.WHITE)
		if run.best <= 0.0:
			PixelUI.text(self, "First run", Vector2(1, 54), 1, PixelUI.DIM)
		elif run.survived > run.best:
			PixelUI.text(self, "New best", Vector2(1, 54), 1, PartVisuals.GREEN)
		else:
			PixelUI.text(self, "Best %s · wave %d" % [LevelMenu.clock(run.best), run.best_wave], Vector2(1, 54), 1, PixelUI.DIM)


	func _wrap(text: String) -> PackedStringArray:
		var lines := PackedStringArray([""])
		for word in text.split(" "):
			var joined := word if lines[-1].is_empty() else lines[-1] + " " + word
			if PixelUI.width(joined) > TEXT_WIDTH and not lines[-1].is_empty():
				lines.append(word)
			else:
				lines[-1] = joined
		return lines
