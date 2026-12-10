class_name WatchView
extends Control

const GRID := 64
const SCALE := 4
const INK := Color("14161b")
const FACE := Color("232731")
const TRACK := Color("353b47")
const LABEL := Color("9aa3b2")
const GOLD := Color("ffd75e")
const BAR_LEFT := 11
const BAR_WIDTH := 42
const BAR_TOP := 1.5
const REDRAW := 1.0 / 15.0

var awake := false

var _wait := 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = REDRAW
		queue_redraw()


func _draw() -> void:
	_circle(INK, 32.0)
	if not awake:
		_dot(status())
		return
	_circle(FACE, 30.5)
	var coins := str(GameState.coins)
	var left := 32 - floori((13 + _width(coins)) / 2.0)
	_coin(left, 7)
	_text(coins, left + 13, 10, PartVisuals.RED if GameState.coins < 0 else GOLD)
	_row(50, 20)
	_row(99, 36)
	var level := get_tree().current_scene as Level
	if level:
		var time := LevelMenu.clock(level.time_left)
		_text(time, 32 - floori(_width(time) / 2.0), 52, Color.WHITE)


static func status() -> Color:
	var worst := 0.0
	for p in GameState.percentiles:
		worst = maxf(worst, GameState.percentiles[p] / GameState.sla_targets[p])
	return _color(worst)


func _row(percentile: int, y: int) -> void:
	_text("P%d" % percentile, BAR_LEFT + 1, y, LABEL)
	var time := "%.1fs" % minf(GameState.percentiles[percentile], 99.9)
	_text(time, BAR_LEFT + BAR_WIDTH - 1 - _width(time), y, Color.WHITE)
	var value: float = GameState.percentiles[percentile]
	var target: float = GameState.sla_targets[percentile]
	var color := _color(value / target)
	if value > target and GameState.failing[percentile] > 0.0:
		var urgency: float = GameState.failing[percentile] / GameState.TUBE
		if fmod(Time.get_ticks_msec() / 1000.0, lerpf(0.6, 0.15, urgency)) < lerpf(0.3, 0.075, urgency):
			color = TRACK
	var top := y + 8
	_rect(BAR_LEFT - 1, top - 1, BAR_WIDTH + 2, 7, INK)
	_rect(BAR_LEFT, top, BAR_WIDTH, 5, TRACK)
	var fill := roundi(BAR_WIDTH * minf(value / (target * BAR_TOP), 1.0))
	_rect(BAR_LEFT, top, fill, 5, color)
	_rect(BAR_LEFT, top, fill, 1, color.lightened(0.45))
	_rect(BAR_LEFT + roundi(BAR_WIDTH / BAR_TOP), top - 2, 1, 9, Color.WHITE)


static func _color(ratio: float) -> Color:
	if ratio <= 0.75:
		return PartVisuals.GREEN
	if ratio <= 1.0:
		return PartVisuals.AMBER
	return PartVisuals.RED


func _circle(color: Color, radius: float) -> void:
	for j in GRID:
		var dy := j + 0.5 - 32.0
		if absf(dy) > radius:
			continue
		var half := roundi(sqrt(radius * radius - dy * dy))
		_rect(32 - half, j, half * 2, 1, color)


func _dot(color: Color) -> void:
	_rect(28, 27, 8, 10, INK)
	_rect(27, 28, 10, 8, INK)
	_rect(29, 28, 6, 8, color)
	_rect(28, 29, 8, 6, color)
	_rect(29, 29, 2, 2, color.lightened(0.5))


func _coin(x: int, y: int) -> void:
	for j in 11:
		for i in 11:
			var d := Vector2(i - 5, j - 5).length()
			if d > 5.3:
				continue
			var color := Color("f5c542")
			if d > 4.3:
				color = Color("6b4a12")
			elif d > 2.8 and i + j < 7:
				color = Color("fff1a8")
			elif d > 2.8 and i + j > 13:
				color = Color("c98e1c")
			elif i == 5 and j > 2 and j < 8:
				color = Color("c98e1c")
			_rect(x + i, y + j, 1, 1, color)


func _text(text: String, x: int, y: int, color: Color) -> void:
	PixelFont.draw(self, text, Vector2(x, y) * SCALE, SCALE, color)


func _width(text: String) -> int:
	return PixelFont.width(text)


func _rect(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x * SCALE, y * SCALE, w * SCALE, h * SCALE), color)
