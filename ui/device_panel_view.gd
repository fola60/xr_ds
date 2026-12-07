class_name DevicePanelView
extends Control

const DIM := Color(0.6, 0.65, 0.7)
const OFF := Color(0.2, 0.22, 0.25)
const TRACK := Color(0.15, 0.17, 0.2)
const CAPTION_TIME := 20.0
const PAD := 28.0
const HEADER := 80.0

static var seen_time := 0.0

var device: Device

var _buttons: Array[Dictionary] = []
var _hover := Vector2(-1, -1)
var _hover_frames := 99
var _last_dropped := 0
var _drop_flash := 0.0
var _demand := 0.0


func open(next: Device) -> void:
	device = next
	_hover_frames = 99
	_drop_flash = 0.0
	if _has_device():
		_last_dropped = _dropped()
		_demand = (device as Server).arrival_rate() if device is Server else 0.0
	queue_redraw()


func press(at: Vector2) -> void:
	for button in _buttons:
		if (button.rect as Rect2).has_point(at):
			var setting: DeviceSetting = button.setting
			setting.choose(1 - setting.value() if setting.kind == DeviceSetting.Kind.TOGGLE else button.index)
			queue_redraw()
			return


func hover(at: Vector2) -> void:
	_hover = at
	_hover_frames = 0


func _process(delta: float) -> void:
	if not _has_device():
		return
	seen_time += delta
	_hover_frames += 1
	var dropped := _dropped()
	if dropped > _last_dropped:
		_drop_flash = 0.4
	_last_dropped = dropped
	_drop_flash = maxf(0.0, _drop_flash - delta)
	if device is Server:
		_demand = lerpf(_demand, (device as Server).arrival_rate(), minf(1.0, delta * 2.0))
	queue_redraw()


func _draw() -> void:
	_buttons.clear()
	if not _has_device():
		return
	Icons.panel(self, Rect2(Vector2.ZERO, size))
	_draw_header()
	if device is Server:
		_draw_server(device as Server)
	elif "dropped" in device:
		_draw_drops(Vector2(PAD + 30, HEADER + 70), _dropped())


func _draw_header() -> void:
	var stripe: Color = device.get("color") if "color" in device else DIM
	Icons.rounded(self, Rect2(PAD, 22, 10, 38), stripe, 4)
	draw_string(ThemeDB.fallback_font, Vector2(PAD + 26, 53), device.display_name(),
		HORIZONTAL_ALIGNMENT_LEFT, 330, 30, Color.WHITE)
	var right := size.x - PAD
	var settings: Array[DeviceSetting] = device.panel_settings()
	for i in range(settings.size() - 1, -1, -1):
		right = _draw_setting(settings[i], right) - 14.0
	draw_line(Vector2(PAD, HEADER), Vector2(size.x - PAD, HEADER), Color(1, 1, 1, 0.1), 2.0)


func _draw_setting(setting: DeviceSetting, right: float) -> float:
	if setting.kind == DeviceSetting.Kind.TOGGLE:
		var rect := Rect2(right - 96, 14, 96, 52)
		var on := setting.value() == 1
		_button(rect, on, setting, 0)
		Icons.draw_icon(self, setting.icons[0], rect.get_center() + Vector2(0, 3), 15, PartVisuals.GREEN if on else PartVisuals.RED)
		return rect.position.x
	var left := right - setting.icons.size() * 64.0 + 8.0
	for i in setting.icons.size():
		var rect := Rect2(left + i * 64.0, 14, 56, 52)
		var chosen := setting.value() == i
		_button(rect, chosen, setting, i)
		Icons.draw_icon(self, setting.icons[i], rect.get_center(), 15, Color.WHITE if chosen else DIM)
	return left


func _button(rect: Rect2, active: bool, setting: DeviceSetting, index: int) -> void:
	var fill := Color(0.17, 0.3, 0.22) if active else Color(0.17, 0.19, 0.22)
	if _hover_frames < 3 and rect.has_point(_hover):
		fill = fill.lightened(0.2)
	Icons.rounded(self, rect, fill, 12, PartVisuals.GREEN if active else Color(1, 1, 1, 0.15))
	_buttons.append({"rect": rect, "setting": setting, "index": index})


func _draw_server(server: Server) -> void:
	var font := ThemeDB.fallback_font
	var caption := Color(DIM, clampf(1.0 - (seen_time - CAPTION_TIME) / 3.0, 0.0, 1.0))

	var y := HEADER + 10.0
	_caption("demand vs capacity", Vector2(PAD, y + 22), caption)
	var capacity := server.capacity()
	Icons.arrows_in(self, Vector2(PAD + 16, y + 56), 14, DIM)
	var bar := Rect2(PAD + 44, y + 38, 380, 36)
	Icons.rounded(self, bar, TRACK, 8)
	var top := maxf(capacity * 1.5, _demand * 1.1)
	var ratio := _demand / capacity if capacity > 0.0 else 0.0
	var fill := PartVisuals.GREEN if ratio < 0.75 else (PartVisuals.AMBER if ratio < 1.0 else PartVisuals.RED)
	var width := bar.size.x * clampf(_demand / top, 0.0, 1.0)
	if width > 4.0:
		Icons.rounded(self, Rect2(bar.position, Vector2(width, bar.size.y)), fill, 8)
	var cap_x := bar.position.x + bar.size.x * capacity / top
	draw_line(Vector2(cap_x, bar.position.y - 8), Vector2(cap_x, bar.end.y + 8), Color.WHITE, 4.0)
	draw_string(font, Vector2(bar.end.x + 16, y + 64), "%.1f / %.1f" % [_demand, capacity],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	draw_string(font, Vector2(bar.end.x + 16, y + 88), "per sec", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, DIM)

	y = HEADER + 112.0
	_caption("queue", Vector2(PAD, y + 22), caption)
	var slots := server.max_queue
	var waiting := server.queue.size()
	var full := float(waiting) / slots
	var lit := PartVisuals.GREEN if full < 0.5 else (PartVisuals.AMBER if full < 0.85 else PartVisuals.RED)
	for i in slots:
		var c := Vector2(PAD + 12 + (i % 16) * 25, y + 46 + floori(i / 16.0) * 25)
		draw_circle(c, 9, lit if i < waiting else OFF)
	_draw_drops(Vector2(size.x - PAD - 92, y + 50), server.dropped, caption)

	y = HEADER + 204.0
	_caption("cores", Vector2(PAD, y + 22), caption)
	for i in server.cpu.cores:
		Icons.chip(self, Rect2(PAD + 12 + i * 64, y + 42, 44, 44), PartVisuals.GREEN, i < server.busy_cores())
	_caption("parts", Vector2(250, y + 22), caption)
	_draw_cpu_card(Rect2(250, y + 34, 160, 64), server.cpu)
	_draw_ram_card(Rect2(424, y + 34, size.x - PAD - 424, 64), server.ram)

	if not server.alive:
		Icons.rounded(self, Rect2(6, HEADER + 4, size.x - 12, size.y - HEADER - 10), Color(0, 0, 0, 0.7), 16)
		Icons.power(self, Vector2(size.x / 2.0, HEADER + (size.y - HEADER) / 2.0 + 8), 46, PartVisuals.RED, 10.0)


func _draw_drops(at: Vector2, count: int, caption := Color(DIM, 0.0)) -> void:
	_caption("dropped", at + Vector2(-16, -28), caption)
	var color := OFF
	if _drop_flash > 0.0:
		color = PartVisuals.RED
	elif count > 0:
		color = PartVisuals.RED.darkened(0.35)
	Icons.cross(self, at, 13 + _drop_flash * 15, color, 6.0)
	draw_string(ThemeDB.fallback_font, at + Vector2(28, 10), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 28,
		Color.WHITE if count > 0 else DIM)


func _draw_cpu_card(rect: Rect2, cpu: CPUPart) -> void:
	Icons.rounded(self, rect, Color(0.14, 0.15, 0.18), 10)
	Icons.chip(self, Rect2(rect.position + Vector2(16, 14), Vector2(36, 36)), PartVisuals.GREEN, true)
	for i in maxi(1, roundi(cpu.clock_ghz)):
		Icons.bolt(self, rect.position + Vector2(80 + i * 30, 32), 15, PartVisuals.AMBER)


func _draw_ram_card(rect: Rect2, ram: RAMPart) -> void:
	Icons.rounded(self, rect, Color(0.14, 0.15, 0.18), 10)
	var row := Vector2(52, 10)
	var top := rect.position + Vector2(16, (rect.size.y - ram.gb * 14 + 4) / 2.0)
	for i in ram.gb:
		Icons.ram_stick(self, Rect2(top + Vector2(0, i * 14), row))


func _caption(text: String, at: Vector2, color: Color) -> void:
	if color.a > 0.01:
		draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)


func _dropped() -> int:
	return int(device.get("dropped")) if "dropped" in device else 0


func _has_device() -> bool:
	return device != null and is_instance_valid(device)
