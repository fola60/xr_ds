class_name PreviewBadgeView
extends Control

const SAME := Color(0.6, 0.63, 0.67)

var _kind := &"cpu"
var _old := 0.0
var _new := 0.0
var _ok := true


func show_change(kind: StringName, old_value: float, new_value: float, ok: bool) -> void:
	_kind = kind
	_old = old_value
	_new = new_value
	_ok = ok
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	Icons.panel(self, Rect2(Vector2.ZERO, size))
	if not _ok:
		Icons.power(self, Vector2(64, size.y / 2.0 + 4), 28, PartVisuals.RED, 7.0)
		draw_string(font, Vector2(116, size.y / 2.0 + 11), "server down", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, PartVisuals.RED)
		return

	if _kind == &"cpu":
		Icons.chip(self, Rect2(30, 48, 44, 44), PartVisuals.GREEN, true)
	else:
		for i in 3:
			draw_circle(Vector2(34 + i * 18, 70), 7, PartVisuals.GREEN)

	var color := SAME
	if _new > _old:
		color = PartVisuals.GREEN
	elif _new < _old:
		color = PartVisuals.RED
	var top := maxf(maxf(_old, _new), 0.001)
	var x := 100.0
	var w := 160.0
	Icons.rounded(self, Rect2(x, 30, maxf(w * _old / top, 8.0), 28), SAME.darkened(0.2), 6)
	Icons.rounded(self, Rect2(x, 82, maxf(w * _new / top, 8.0), 28), color, 6)
	draw_string(font, Vector2(x + w + 10, 53), _format(_old), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, SAME)
	draw_string(font, Vector2(x + w + 10, 105), _format(_new), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, color)
	if _new != _old:
		Icons.triangle(self, Vector2(size.x - 30, size.y / 2.0), 15, color, _new > _old)


func _format(value: float) -> String:
	return "%.1f" % value if value < 10.0 and value != roundf(value) else str(roundi(value))
