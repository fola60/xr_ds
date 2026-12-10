class_name PreviewBadgeView
extends Control

const GRID := Vector2i(90, 35)
const SAME := Color(1, 1, 1, 0.6)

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
	PixelUI.box(self, Rect2i(Vector2i.ZERO, GRID), Color(1, 1, 1, 0.5), PixelUI.GLASS)
	if not _ok:
		PixelUI.icon(self, &"power", Vector2(14, 17), 2, PartVisuals.RED)
		PixelUI.text(self, "server down", Vector2(28, 13), 2, PartVisuals.RED)
		return

	if _kind == &"cpu":
		PixelUI.icon(self, &"chip", Vector2(11, 17), 2, PartVisuals.GREEN)
	else:
		for i in 3:
			PixelUI.cells(self, 5 + i * 5, 15, 3, 3, PartVisuals.GREEN)

	var color := SAME
	if _new > _old:
		color = PartVisuals.GREEN
	elif _new < _old:
		color = PartVisuals.RED
	var top := maxf(maxf(_old, _new), 0.001)
	var x := 24
	var w := 36
	PixelUI.cells(self, x, 7, maxi(roundi(w * _old / top), 2), 7, SAME.darkened(0.3))
	PixelUI.cells(self, x, 20, maxi(roundi(w * _new / top), 2), 7, color)
	PixelUI.text(self, _format(_old), Vector2(x + w + 3, 8), 1, SAME)
	PixelUI.text(self, _format(_new), Vector2(x + w + 3, 21), 1, color)
	if _new != _old:
		PixelUI.icon(self, &"up" if _new > _old else &"down", Vector2(GRID.x - 7, GRID.y / 2.0), 1, color)


func _format(value: float) -> String:
	return "%.1f" % value if value < 10.0 and value != roundf(value) else str(roundi(value))
