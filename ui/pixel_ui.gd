class_name PixelUI
extends RefCounted

const DOT := 4
const SHADOW := Color(0, 0, 0, 0.45)
const LINE := Color(1, 1, 1, 0.85)
const DIM := Color(1, 1, 1, 0.6)
const GLASS := Color(0.06, 0.07, 0.09, 0.4)
const GREEN := Color("6bff8a")
const ICONS := {
	&"play": ["100000", "110000", "111000", "111100", "111110", "111100", "111000", "110000", "100000"],
	&"round_robin": ["00011110000", "00100011000", "01000010000", "01000000000", "01000000000", "01000000010", "01000000010", "01000000010", "00100000100", "00011111000"],
	&"grid": ["111101111", "111101111", "111101111", "111101111", "000000000", "111101111", "111101111", "111101111", "111101111"],
	&"lock": ["0011100", "0100010", "0100010", "1111111", "1111111", "1110111", "1111111"],
	&"tick": ["0000001", "0000010", "1000100", "0101000", "0010000"],
	&"back": ["0001", "0010", "0100", "1000", "0100", "0010", "0001"],
	&"power": ["000010000", "001010100", "010010010", "100010001", "100000001", "100000001", "010000010", "001111100"],
	&"least_connections": ["11000000", "11000000", "11000011", "11000011", "11000011", "11011011", "11011011", "11011011", "11011011"],
	&"instant_retry": ["1001001000", "0100100100", "0010010010", "0001001001", "0010010010", "0100100100", "1001001000"],
	&"backoff": ["1001000001000", "0100100000100", "0010010000010", "0001001000001", "0010010000010", "0100100000100", "1001000001000"],
	&"limit": ["000000011", "000000011", "000100011", "000010011", "111111011", "000010011", "000100011", "000000011", "000000011"],
	&"arrows_in": ["10001000", "01000100", "00100010", "00010001", "00100010", "01000100", "10001000"],
	&"cross": ["1000001", "0100010", "0010100", "0001000", "0010100", "0100010", "1000001"],
	&"chip": ["001010100", "011111110", "111111111", "011111110", "111111111", "011111110", "111111111", "011111110", "001010100"],
	&"bolt": ["00110", "01100", "11000", "11110", "00110", "01100", "11000", "10000"],
	&"up": ["0001000", "0011100", "0111110", "1111111"],
	&"down": ["1111111", "0111110", "0011100", "0001000"],
}


static func cells(ci: CanvasItem, x: int, y: int, w: int, h: int, color: Color) -> void:
	ci.draw_rect(Rect2(x * DOT, y * DOT, w * DOT, h * DOT), color)


static func rect(box: Rect2i) -> Rect2:
	return Rect2(Vector2(box.position * DOT), Vector2(box.size * DOT))


static func box(ci: CanvasItem, area: Rect2i, line: Color, fill := Color.TRANSPARENT) -> void:
	var x := area.position.x
	var y := area.position.y
	var w := area.size.x
	var h := area.size.y
	cells(ci, x + 1, y + 1, w - 2, h - 2, fill)
	cells(ci, x + 1, y, w - 2, 1, line)
	cells(ci, x + 1, y + h - 1, w - 2, 1, line)
	cells(ci, x, y + 1, 1, h - 2, line)
	cells(ci, x + w - 1, y + 1, 1, h - 2, line)


static func icon(ci: CanvasItem, name: StringName, center: Vector2, scale: int, color: Color) -> void:
	var rows: Array = ICONS[name]
	var at := (center - Vector2(rows[0].length(), rows.size()) * scale / 2.0).round()
	PixelFont.bits(ci, rows, (at + Vector2.ONE * 0.5) * DOT, scale * DOT, SHADOW)
	PixelFont.bits(ci, rows, at * DOT, scale * DOT, color)


static func text(ci: CanvasItem, value: String, at: Vector2, scale: int, color: Color) -> void:
	value = value.to_upper()
	PixelFont.draw(ci, value, (at + Vector2.ONE * 0.5) * DOT, scale * DOT, Color(SHADOW, SHADOW.a * color.a))
	PixelFont.draw(ci, value, at * DOT, scale * DOT, color)


static func text_centered(ci: CanvasItem, value: String, top_center: Vector2, scale: int, color: Color) -> void:
	text(ci, value, Vector2(roundi(top_center.x - width(value, scale) / 2.0), top_center.y), scale, color)


static func width(value: String, scale := 1) -> int:
	return PixelFont.width(value.to_upper()) * scale
