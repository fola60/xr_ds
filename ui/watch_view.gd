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
const GLYPHS := {
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"],
	"3": ["111", "001", "111", "001", "111"],
	"4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"],
	"7": ["111", "001", "001", "010", "010"],
	"8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "111"],
	"P": ["110", "101", "110", "100", "100"],
	"s": ["011", "100", "010", "001", "110"],
	".": ["0", "0", "0", "0", "1"],
	"-": ["000", "000", "111", "000", "000"],
}

var awake := false


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	_circle(INK, 32.0)
	if not awake:
		_dot(status())
		return
	_circle(FACE, 30.5)
	var coins := str(GameState.coins)
	var left := 32 - floori((13 + _width(coins)) / 2.0)
	_coin(left, 9)
	_text(coins, left + 13, 12, PartVisuals.RED if GameState.coins < 0 else GOLD)
	_row(50, 23)
	_row(99, 40)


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
	if percentile == 50 and GameState.p50_failing_for > 0.0:
		var urgency := GameState.p50_failing_for / GameState.FAIL_LIMIT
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
	for ch in text:
		var glyph: Array = GLYPHS.get(ch, [])
		for j in glyph.size():
			for i in glyph[j].length():
				if glyph[j][i] == "1":
					_rect(x + i, y + j, 1, 1, color)
		x += _advance(ch)


func _width(text: String) -> int:
	var width := 0
	for ch in text:
		width += _advance(ch)
	return width - 1


func _advance(ch: String) -> int:
	return GLYPHS.get(ch, ["000"])[0].length() + 1


func _rect(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x * SCALE, y * SCALE, w * SCALE, h * SCALE), color)
