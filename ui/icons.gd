class_name Icons

const PANEL := Color(0.07, 0.08, 0.1, 0.92)
const PANEL_BORDER := Color(1, 1, 1, 0.12)

static var _box: StyleBoxFlat


static func rounded(ci: CanvasItem, rect: Rect2, fill: Color, radius := 12, border := Color.TRANSPARENT) -> void:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.anti_aliasing = true
	_box.bg_color = fill
	_box.set_corner_radius_all(radius)
	_box.border_color = border
	_box.set_border_width_all(2 if border.a > 0.0 else 0)
	ci.draw_style_box(_box, rect)


static func panel(ci: CanvasItem, rect: Rect2) -> void:
	rounded(ci, rect.grow(-2.0), PANEL, 20, PANEL_BORDER)


static func draw_icon(ci: CanvasItem, icon: StringName, c: Vector2, r: float, color: Color) -> void:
	match icon:
		&"power":
			power(ci, c, r, color)
		&"round_robin":
			round_robin(ci, c, r, color)
		&"least_connections":
			least_connections(ci, c, r, color)
		&"instant_retry":
			retry_arrows(ci, c, r, color, [0.0, 0.35, 0.7])
		&"backoff":
			retry_arrows(ci, c, r, color, [0.0, 0.5, 1.5])
		&"limit":
			limit(ci, c, r, color)


static func power(ci: CanvasItem, c: Vector2, r: float, color: Color, width := 4.0) -> void:
	ci.draw_arc(c, r, -PI / 2.0 + 0.7, -PI / 2.0 - 0.7 + TAU, 32, color, width, true)
	ci.draw_line(c + Vector2(0, -r * 1.2), c + Vector2(0, -r * 0.2), color, width, true)


static func cross(ci: CanvasItem, c: Vector2, r: float, color: Color, width := 5.0) -> void:
	ci.draw_line(c + Vector2(-r, -r), c + Vector2(r, r), color, width, true)
	ci.draw_line(c + Vector2(-r, r), c + Vector2(r, -r), color, width, true)


static func triangle(ci: CanvasItem, c: Vector2, r: float, color: Color, up := true) -> void:
	var s := -1.0 if up else 1.0
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, s * r), c + Vector2(r, -s * r * 0.8), c + Vector2(-r, -s * r * 0.8),
	]), color)


static func chip(ci: CanvasItem, rect: Rect2, color: Color, lit: bool) -> void:
	var pin := rect.size.x * 0.14
	var pin_color := Color(0.45, 0.48, 0.52)
	for i in 3:
		var t := (i + 1) / 4.0
		var x := rect.position.x + rect.size.x * t
		var y := rect.position.y + rect.size.y * t
		ci.draw_line(Vector2(x, rect.position.y - pin), Vector2(x, rect.end.y + pin), pin_color, 3.0)
		ci.draw_line(Vector2(rect.position.x - pin, y), Vector2(rect.end.x + pin, y), pin_color, 3.0)
	ci.draw_rect(rect, Color(0.13, 0.14, 0.16))
	ci.draw_rect(rect.grow(-rect.size.x * 0.22), color if lit else Color(0.26, 0.28, 0.31))


static func bolt(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array([
		Vector2(0.2, -1), Vector2(-0.5, 0.1), Vector2(-0.05, 0.1),
		Vector2(-0.25, 1), Vector2(0.5, -0.15), Vector2(0.05, -0.15),
	])
	for i in points.size():
		points[i] = c + points[i] * r
	ci.draw_colored_polygon(points, color)


static func ram_stick(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_rect(rect, Color(0.85, 0.22, 0.2))
	ci.draw_rect(Rect2(rect.position.x, rect.end.y - 3.0, rect.size.x, 3.0), Color(0.95, 0.75, 0.3))


static func arrows_in(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	for dx: float in [-r * 0.6, r * 0.4]:
		ci.draw_polyline(PackedVector2Array([
			c + Vector2(dx - r * 0.4, -r * 0.7), c + Vector2(dx + r * 0.4, 0), c + Vector2(dx - r * 0.4, r * 0.7),
		]), color, 4.0, true)


static func round_robin(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var start := -PI * 0.4
	var end := start + TAU * 0.8
	ci.draw_arc(c, r, start, end, 24, color, 4.0, true)
	var normal := Vector2(cos(end), sin(end))
	var tangent := Vector2(-sin(end), cos(end))
	var tip := c + normal * r
	ci.draw_colored_polygon(PackedVector2Array([
		tip + tangent * r * 0.55, tip + normal * r * 0.4, tip - normal * r * 0.4,
	]), color)


static func least_connections(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var heights := [1.0, 0.45, 0.75]
	for i in 3:
		var h: float = heights[i] * r * 1.8
		var rect := Rect2(c.x - r + i * r * 0.75, c.y + r * 0.9 - h, r * 0.5, h)
		ci.draw_rect(rect, color if i == 1 else Color(color, 0.35))


static func retry_arrows(ci: CanvasItem, c: Vector2, r: float, color: Color, spots: Array) -> void:
	for spot: float in spots:
		var x := c.x - r + spot * r * 1.1
		ci.draw_polyline(PackedVector2Array([
			Vector2(x - r * 0.25, c.y - r * 0.5), Vector2(x + r * 0.15, c.y), Vector2(x - r * 0.25, c.y + r * 0.5),
		]), color, 4.0, true)


static func limit(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_line(c + Vector2(-r, 0), c + Vector2(r * 0.2, 0), color, 4.0, true)
	ci.draw_line(c + Vector2(r * 0.45, -r), c + Vector2(r * 0.45, r), color, 5.0, true)
	triangle(ci, c + Vector2(r * 0.05, 0), r * 0.35, color)
