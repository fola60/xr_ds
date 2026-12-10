class_name DevicePanelView
extends Control

const OFF := Color(1, 1, 1, 0.15)
const TRACK := Color(1, 1, 1, 0.1)
const CAPTION_TIME := 20.0
const GRID := Vector2i(160, 116)
const DATA := Color(0.62, 0.45, 1.0)
const REDRAW := 1.0 / 15.0

static var seen_time := 0.0

var device: Device

var _buttons: Array[Dictionary] = []
var _hover := Vector2(-1, -1)
var _hover_frames := 99
var _last_dropped := 0
var _drop_flash := 0.0
var _demand := 0.0
var _wait := 0.0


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
	_wait -= delta
	if _wait <= 0.0 or _hover_frames == 0:
		_wait = REDRAW
		queue_redraw()


func _draw() -> void:
	_buttons.clear()
	if not _has_device():
		return
	PixelUI.box(self, Rect2i(Vector2i.ZERO, GRID), Color(1, 1, 1, 0.5), PixelUI.GLASS)
	_draw_header()
	if device is Server:
		_draw_server(device as Server)
	elif "dropped" in device:
		_draw_drops(Vector2i(10, 34), _dropped())


func _draw_header() -> void:
	var stripe: Color = device.get("color") if "color" in device else PixelUI.DIM
	PixelUI.cells(self, 6, 5, 2, 10, stripe)
	PixelUI.text(self, device.display_name().get_slice("\n", 0), Vector2(12, 5), 2, Color.WHITE)
	var right := GRID.x - 6
	var settings: Array[DeviceSetting] = device.panel_settings()
	for i in range(settings.size() - 1, -1, -1):
		right = _draw_setting(settings[i], right) - 3
	PixelUI.cells(self, 4, 20, GRID.x - 8, 1, Color(1, 1, 1, 0.12))


func _draw_setting(setting: DeviceSetting, right: int) -> int:
	if setting.kind == DeviceSetting.Kind.TOGGLE:
		var on := setting.value() == 1
		var area := Rect2i(right - 16, 3, 16, 14)
		var color := PixelUI.GREEN if on else PartVisuals.RED
		_button(area, setting, 0, color, on)
		PixelUI.icon(self, setting.icons[0], Vector2(area.get_center()), 1, color)
		return area.position.x
	var left := right - setting.icons.size() * 17 + 1
	for i in setting.icons.size():
		var area := Rect2i(left + i * 17, 3, 16, 14)
		var chosen := setting.value() == i
		_button(area, setting, i, PixelUI.GREEN if chosen else PixelUI.DIM, chosen)
		PixelUI.icon(self, setting.icons[i], Vector2(area.get_center()), 1, Color.WHITE if chosen else PixelUI.DIM)
	return left


func _button(area: Rect2i, setting: DeviceSetting, index: int, color: Color, active: bool) -> void:
	var r := PixelUI.rect(area)
	var lit := _hover_frames < 3 and r.has_point(_hover)
	PixelUI.box(self, area, color, Color(color, (0.2 if active else 0.05) + (0.15 if lit else 0.0)))
	_buttons.append({"rect": r, "setting": setting, "index": index})


func _draw_server(server: Server) -> void:
	var caption := Color(PixelUI.DIM, clampf(1.0 - (seen_time - CAPTION_TIME) / 3.0, 0.0, 1.0))

	_caption("demand vs capacity", Vector2(6, 24), caption)
	var capacity := server.capacity()
	PixelUI.icon(self, &"arrows_in", Vector2(10, 37), 1, PixelUI.DIM)
	var bar := Rect2i(16, 33, 96, 8)
	PixelUI.cells(self, bar.position.x, bar.position.y, bar.size.x, bar.size.y, TRACK)
	var top := maxf(capacity * 1.5, _demand * 1.1)
	var ratio := _demand / capacity if capacity > 0.0 else 0.0
	var fill := PartVisuals.GREEN if ratio < 0.75 else (PartVisuals.AMBER if ratio < 1.0 else PartVisuals.RED)
	var width := roundi(bar.size.x * clampf(_demand / top, 0.0, 1.0))
	PixelUI.cells(self, bar.position.x, bar.position.y, width, bar.size.y, fill)
	PixelUI.cells(self, bar.position.x, bar.position.y, width, 1, fill.lightened(0.4))
	PixelUI.cells(self, bar.position.x + roundi(bar.size.x * capacity / top), bar.position.y - 2, 1, bar.size.y + 4, Color.WHITE)
	PixelUI.text(self, "%.1f/%.1f" % [_demand, capacity], Vector2(116, 32), 1, Color.WHITE)
	PixelUI.text(self, "per sec", Vector2(116, 39), 1, PixelUI.DIM)

	_caption("memory  data · requests", Vector2(6, 46), caption)
	var memory := server.memory_mb()
	var used := server.stored_mb + server.request_mb()
	var meter := Rect2i(16, 53, 96, 8)
	PixelUI.cells(self, meter.position.x, meter.position.y, meter.size.x, meter.size.y, TRACK)
	var data_width := roundi(meter.size.x * clampf(server.stored_mb / memory, 0.0, 1.0))
	var request_width := roundi(meter.size.x * clampf(used / memory, 0.0, 1.0)) - data_width
	PixelUI.cells(self, meter.position.x, meter.position.y, data_width, meter.size.y, DATA)
	PixelUI.cells(self, meter.position.x + data_width, meter.position.y, request_width, meter.size.y, Color.WHITE.darkened(0.15))
	PixelUI.text(self, "%.1f/%dGB" % [used / Server.MB_PER_GB, server.memory_gb()], Vector2(116, 54), 1, PartVisuals.RED if used / memory > 0.85 else Color.WHITE)

	_caption("queue", Vector2(6, 64), caption)
	var slots := mini(server.max_queue, 32)
	var waiting := server.queue.size()
	var full := float(waiting) / maxi(slots, 1)
	var lit := PartVisuals.GREEN if full < 0.5 else (PartVisuals.AMBER if full < 0.85 else PartVisuals.RED)
	for i in slots:
		PixelUI.cells(self, 7 + (i % 16) * 6, 71 + floori(i / 16.0) * 6, 4, 4, lit if i < waiting else OFF)
	_draw_drops(Vector2i(124, 71), server.dropped, caption)

	_caption("cores", Vector2(6, 86), caption)
	for i in server.cpu.cores:
		PixelUI.icon(self, &"chip", Vector2(11 + i * 13, 101), 1, PartVisuals.GREEN if i < server.busy_cores() else OFF)
	_caption("parts", Vector2(62, 86), caption)
	var cpu_card := Rect2i(62, 93, 40, 18)
	PixelUI.box(self, cpu_card, Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.04))
	PixelUI.icon(self, &"chip", Vector2(cpu_card.position.x + 8, cpu_card.get_center().y), 1, PartVisuals.GREEN)
	for i in maxi(1, roundi(server.cpu.clock_ghz)):
		PixelUI.icon(self, &"bolt", Vector2(cpu_card.position.x + 19 + i * 7, cpu_card.get_center().y), 1, PartVisuals.AMBER)
	var ram_card := Rect2i(106, 93, GRID.x - 112, 18)
	PixelUI.box(self, ram_card, Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.04))
	var sticks := mini(server.memory_gb(), 5)
	var stick_top := ram_card.get_center().y - floori(sticks * 3 / 2.0) + 1
	for i in sticks:
		PixelUI.cells(self, ram_card.position.x + 4, stick_top + i * 3, 14, 2, PartVisuals.GREEN)
		PixelUI.cells(self, ram_card.position.x + 10, stick_top + i * 3 + 1, 1, 1, Color(0, 0, 0, 0.5))

	if not server.alive:
		PixelUI.cells(self, 2, 22, GRID.x - 4, GRID.y - 24, Color(0, 0, 0, 0.7))
		PixelUI.icon(self, &"power", Vector2(GRID.x / 2.0, 56), 4, PartVisuals.RED)
		PixelUI.text_centered(self, server.down_reason, Vector2(GRID.x / 2.0, 78), 2, PartVisuals.RED)


func _draw_drops(at: Vector2i, count: int, caption := Color(PixelUI.DIM, 0.0)) -> void:
	_caption("dropped", Vector2(at.x - 2, at.y - 8), caption)
	var color := OFF
	if _drop_flash > 0.0:
		color = PartVisuals.RED
	elif count > 0:
		color = PartVisuals.RED.darkened(0.35)
	PixelUI.icon(self, &"cross", Vector2(at.x + 3, at.y + 5), 2 if _drop_flash > 0.0 else 1, color)
	PixelUI.text(self, str(count), Vector2(at.x + 12, at.y), 2, Color.WHITE if count > 0 else PixelUI.DIM)


func _caption(text: String, at: Vector2, color: Color) -> void:
	if color.a > 0.01:
		PixelUI.text(self, text, at, 1, color)


func _dropped() -> int:
	return int(device.get("dropped")) if "dropped" in device else 0


func _has_device() -> bool:
	return device != null and is_instance_valid(device)
