class_name DevicePanelView
extends Control

const OFF := Color(1, 1, 1, 0.15)
const TRACK := Color(1, 1, 1, 0.1)
const CAPTION_TIME := 20.0
const GRID := Vector2i(160, 116)
const SERVER_GRID := Vector2i(160, 130)
const DATA := Color(0.62, 0.45, 1.0)
const REDRAW := 1.0 / 15.0
const MAX_LINKS := 6
const LOAD_CELLS := 10
const LINK_ROW := 11
const THRESHOLD_X := 64

static var seen_time := 0.0
static var _seen_frame := -1

var device: Device

var _buttons: Array[Dictionary] = []
var _hover := Vector2(-1, -1)
var _hover_frames := 99
var _last_dropped := 0
var _drop_flash := 0.0
var _demand := 0.0
var _wait := 0.0
var _help_mode := ""


func open(next: Device) -> void:
	device = next
	_help_mode = ""
	_hover_frames = 99
	_drop_flash = 0.0
	if _has_device():
		_last_dropped = _dropped()
		_demand = (device as Server).arrival_rate() if device is Server else 0.0
	queue_redraw()


func press(at: Vector2) -> void:
	for button in _buttons:
		if (button.rect as Rect2).has_point(at):
			if button.has("help"):
				var mode: String = button.help
				_help_mode = "" if _help_mode == mode else mode
				queue_redraw()
				return
			var setting: DeviceSetting = button.setting
			setting.choose(1 - setting.value() if setting.kind == DeviceSetting.Kind.TOGGLE else button.index)
			queue_redraw()
			return
	if not _help_mode.is_empty():
		_help_mode = ""
		queue_redraw()


func button_at(at: Vector2) -> bool:
	for button in _buttons:
		if (button.rect as Rect2).has_point(at):
			return true
	return false


func hover(at: Vector2) -> void:
	_hover = at
	_hover_frames = 0


func _process(delta: float) -> void:
	if not _has_device():
		return
	if Engine.get_process_frames() != _seen_frame:
		_seen_frame = Engine.get_process_frames()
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


## The screen's size in cells for its device.
func grid() -> Vector2i:
	var base := Vector2i(GRID.x, 60 if not _text_settings().is_empty() else 46)
	if device is Server:
		base = SERVER_GRID
	elif device is Cache:
		base = Vector2i(GRID.x, 54)
	elif device is Database:
		base = Vector2i(GRID.x, 64)
	elif device is MessageQueue:
		base = Vector2i(GRID.x, 54)
	elif device is LoadBalancer:
		base = Vector2i(GRID.x, 24 + (17 if not _text_settings().is_empty() else 0) + 17 + 19 + (20 if device.auto else 0) + 4 + maxi(_links().size(), 1) * LINK_ROW + 20)
	if not _help_mode.is_empty():
		var lines := PixelUI.wrap(_active_help_text(), GRID.x - 16)
		base.y = maxi(base.y, 34 + lines.size() * 8 + 14)
	return base


func _draw() -> void:
	_buttons.clear()
	if not _has_device():
		return
	PixelUI.box(self, Rect2i(Vector2i.ZERO, grid()), Color(1, 1, 1, 0.5), PixelUI.GLASS)
	_draw_header()
	if not _help_mode.is_empty():
		_draw_help_overlay()
		return
	var top := _draw_text_settings(24)
	if device is Server:
		_draw_server(device as Server)
	elif device is LoadBalancer:
		_draw_load_balancer(device as LoadBalancer, top)
	elif device is Database:
		_draw_database(device as Database)
	elif device is Cache:
		_draw_cache(device as Cache)
	elif device is MessageQueue:
		_draw_message_queue(device as MessageQueue)


func _text_settings() -> Array[DeviceSetting]:
	var found: Array[DeviceSetting] = []
	for setting in device.panel_settings():
		if not setting.labels.is_empty():
			found.append(setting)
	return found


## Settings with names show as a row of text buttons; returns the y below them.
func _draw_text_settings(top: int, settings := _text_settings()) -> int:
	if settings.is_empty():
		return top
	var x := 6
	for setting in settings:
		for i in setting.labels.size():
			var width := PixelUI.width(setting.labels[i]) + 8
			var area := Rect2i(x, top, width, 13)
			var chosen := setting.value() == (1 if setting.kind == DeviceSetting.Kind.TOGGLE else i)
			var index := (1 - setting.value()) if setting.kind == DeviceSetting.Kind.TOGGLE else i
			_button(area, setting, index, PixelUI.GREEN if chosen else PixelUI.DIM, chosen)
			PixelUI.text(self, setting.labels[i], Vector2(x + 4, top + 4), 1, Color.WHITE if chosen else PixelUI.DIM)
			x += width + 3
		x += 3
	return top + 17


func _draw_stat(label: String, value: String, at: Vector2) -> void:
	PixelUI.text(self, label, at, 1, PixelUI.DIM)
	PixelUI.text(self, value, at + Vector2(PixelUI.width(label) + 4, 0), 1, Color.WHITE)


## The devices a load balancer sends to, at most MAX_LINKS.
func _links() -> Array[Device]:
	var found: Array[Device] = []
	if device is LoadBalancer:
		for d in device.downstream:
			if is_instance_valid(d) and found.size() < MAX_LINKS:
				found.append(d)
	return found


func _draw_load_balancer(balancer: LoadBalancer, top: int) -> void:
	var modes: Array[DeviceSetting] = [balancer.mode_setting()]
	_draw_text_settings(top, modes)
	var y := top + 17
	var capacity := balancer.running_capacity()
	var scale := maxf(maxf(capacity, balancer.traffic) * 1.25, 1.0)
	var bar := Rect2i(36, y, 84, 6)
	PixelUI.text(self, "Traffic", Vector2(6, y), 1, PixelUI.DIM)
	PixelUI.cells(self, bar.position.x, bar.position.y, bar.size.x, bar.size.y, TRACK)
	PixelUI.cells(self, bar.position.x, bar.position.y, roundi(bar.size.x * balancer.traffic / scale), bar.size.y, PartVisuals.GREEN if balancer.traffic <= capacity else PartVisuals.RED)
	PixelUI.cells(self, bar.position.x + roundi(bar.size.x * capacity / scale), y - 2, 1, bar.size.y + 4, Color.WHITE)
	PixelUI.text(self, "%.1f/%.0f" % [balancer.traffic, capacity], Vector2(124, y), 1, Color.WHITE)
	y += 10
	var cost: int = balancer.servers().reduce(func(total: int, d: Server) -> int: return total + d.upkeep(), balancer.upkeep())
	_draw_stat("Running cost", "%d/min" % cost, Vector2(6, y))
	y += 9
	if balancer.auto:
		PixelUI.text(self, "Add above", Vector2(6, y + 1), 1, PixelUI.DIM)
		for up in [false, true]:
			var area := Rect2i(58 + (42 if up else 0), y - 1, 11, 9)
			_button(area, DeviceSetting.toggle(&"next", func() -> bool: return false, func(_on: bool) -> void: balancer.step_scale_pct(up)), 0, PixelUI.LINE, false)
			PixelUI.icon(self, &"next" if up else &"back", Vector2(area.get_center()), 1, Color.WHITE)
		PixelUI.text_centered(self, "%d%%" % balancer.scale_up_pct, Vector2(84, y + 1), 1, PixelUI.GOLD)
		_draw_help_circle(Vector2(GRID.x - 13, y + 3.5), "auto")
		y += 12
		PixelUI.text(self, balancer.last_action, Vector2(6, y), 1, PixelUI.DIM)
		y += 9
	PixelUI.cells(self, 4, y, GRID.x - 8, 1, Color(1, 1, 1, 0.12))
	y += 4
	var links := _links()
	if links.is_empty():
		PixelUI.text(self, "No connections", Vector2(6, y + 1), 1, PartVisuals.RED)
		y += LINK_ROW
	for link in links:
		_draw_link(balancer, link, y)
		y += LINK_ROW
	y += 2
	_draw_stat("Forwarded", str(balancer.forwarded), Vector2(6, y + 3))
	_draw_drops(Vector2i(124, y), balancer.dropped)


func _draw_link(balancer: LoadBalancer, link: Device, y: int) -> void:
	var server: Server = link as Server
	var on := server != null and (server.alive or server.starting())
	var light := PixelUI.DIM if not on else (PartVisuals.AMBER if server.starting() or server.draining else PartVisuals.GREEN)
	var dot := Rect2i(6, y - 1, 9, 9)
	if server and not balancer.auto:
		_button(dot, DeviceSetting.toggle(&"power", func() -> bool: return server.alive, func(_on: bool) -> void: balancer.switch(server)), 0, light, true)
	else:
		PixelUI.box(self, dot, light, Color(light, 0.2))
	PixelUI.cells(self, 9, y + 2, 3, 3, light)
	PixelUI.text(self, link.short_name(), Vector2(19, y + 1), 1, Color.WHITE)
	if server == null:
		return
	if balancer.auto:
		_draw_pin(balancer, server, y)
	var state := _link_state(balancer, server)
	if not state.is_empty():
		PixelUI.text(self, state, Vector2(GRID.x - 6 - PixelUI.width(state), y + 1), 1, PixelUI.DIM if state == "Off" else PartVisuals.AMBER)
		return
	var count := server.current_load()
	var value := str(count)
	PixelUI.text(self, value, Vector2(GRID.x - 6 - PixelUI.width(value), y + 1), 1, Color.WHITE)
	if not balancer.auto:
		for c in LOAD_CELLS:
			PixelUI.cells(self, 70 + c * 5, y + 1, 4, 5, PartVisuals.GREEN if c < count else OFF)


func _draw_pin(balancer: LoadBalancer, server: Server, y: int) -> void:
	var pinned := balancer.is_pinned(server)
	var area := Rect2i(THRESHOLD_X + 4, y - 1, 34, 9)
	var color := PixelUI.GREEN if pinned else PixelUI.DIM
	_button(area, DeviceSetting.toggle(&"pin", func() -> bool: return pinned, func(_on: bool) -> void: balancer.toggle_pin(server)), 0, color, pinned)
	PixelUI.text_centered(self, "Always" if pinned else "Auto", Vector2(area.get_center().x, y + 1), 1, Color.WHITE if pinned else PixelUI.DIM)


func _link_state(balancer: LoadBalancer, server: Server) -> String:
	if server.broken and server.boot_left() > 0.0:
		return "Down %ds" % ceili(server.boot_left())
	if server.starting():
		return "Boot %ds" % ceili(server.boot_left())
	if server.draining:
		return "Drain"
	if not server.alive:
		return "Off"
	if balancer.off_in(server) >= 0.0:
		return "Off %ds" % ceili(balancer.off_in(server))
	return ""


func _draw_database(database: Database) -> void:
	PixelUI.text(self, "Queue", Vector2(6, 24), 1, PixelUI.DIM)
	var slots := mini(database.max_queue, 32)
	var waiting := database.queue.size()
	var full := float(waiting) / maxi(slots, 1)
	var lit := PartVisuals.GREEN if full < 0.5 else (PartVisuals.AMBER if full < 0.85 else PartVisuals.RED)
	for i in slots:
		PixelUI.cells(self, 7 + (i % 16) * 6, 32 + floori(i / 16.0) * 6, 4, 4, lit if i < waiting else OFF)
	_draw_stat("Working", "%d/%d" % [database.working(), database.connections], Vector2(6, 46))
	_draw_stat("Stored", "%d/%d" % [database.stored_keys.size(), database.storage], Vector2(62, 46))
	_draw_stat("Reads", str(database.reads), Vector2(6, 55))
	_draw_stat("Writes", str(database.writes), Vector2(62, 55))
	_draw_drops(Vector2i(124, 32), database.dropped)


func _draw_cache(cache: Cache) -> void:
	var rate := cache.hit_rate()
	PixelUI.text(self, "Hit rate", Vector2(6, 24), 1, PixelUI.DIM)
	var bar := Rect2i(6, 32, 96, 8)
	PixelUI.cells(self, bar.position.x, bar.position.y, bar.size.x, bar.size.y, TRACK)
	PixelUI.cells(self, bar.position.x, bar.position.y, roundi(bar.size.x * rate), bar.size.y, PartVisuals.GREEN)
	PixelUI.text(self, "%d%%" % roundi(100.0 * rate), Vector2(106, 33), 1, Color.WHITE)
	_draw_stat("Hits", str(cache.hits), Vector2(6, 44))
	_draw_stat("Misses", str(cache.misses), Vector2(56, 44))
	_draw_drops(Vector2i(124, 32), cache.dropped)


func _draw_message_queue(mq: MessageQueue) -> void:
	var full := mq.queue.size() / float(mq.capacity)
	PixelUI.text(self, "Waiting", Vector2(6, 24), 1, PixelUI.DIM)
	var bar := Rect2i(6, 32, 96, 8)
	PixelUI.cells(self, bar.position.x, bar.position.y, bar.size.x, bar.size.y, TRACK)
	PixelUI.cells(self, bar.position.x, bar.position.y, roundi(bar.size.x * full), bar.size.y, PartVisuals.AMBER if full < 0.8 else PartVisuals.RED)
	PixelUI.text(self, "%d/%d" % [mq.queue.size(), mq.capacity], Vector2(106, 33), 1, Color.WHITE)
	_draw_stat("Passed on", str(mq.forwarded), Vector2(6, 44))
	_draw_drops(Vector2i(124, 32), mq.dropped)


func _draw_header() -> void:
	var stripe: Color = device.get("color") if "color" in device else PixelUI.DIM
	PixelUI.cells(self, 6, 5, 2, 10, stripe)
	PixelUI.text(self, device.display_name().get_slice("\n", 0), Vector2(12, 5), 2, Color.WHITE)
	var right := GRID.x - 6
	var settings: Array[DeviceSetting] = device.panel_settings()
	for i in range(settings.size() - 1, -1, -1):
		if settings[i].labels.is_empty():
			right = _draw_setting(settings[i], right) - 3
	if not device.help_text().is_empty():
		_draw_help_circle(Vector2(right - 7, 10), "main")
	PixelUI.cells(self, 4, 20, GRID.x - 8, 1, Color(1, 1, 1, 0.12))


func _draw_help_circle(center: Vector2, mode: String) -> void:
	var area := Rect2i(roundi(center.x - 7), roundi(center.y - 7), 14, 14)
	var r := PixelUI.rect(area)
	var active := _help_mode == mode
	var lit := _hover_frames < 3 and r.has_point(_hover)
	var color := PixelUI.GREEN if active else (Color.WHITE if lit else PixelUI.LINE)
	PixelUI.circle(self, center, 6.0, color, Color(color, 0.25 if active else (0.18 if lit else 0.08)))
	PixelUI.icon(self, &"help", center, 1, color)
	_buttons.append({"rect": r, "help": mode})


func _active_help_text() -> String:
	if _help_mode == "auto" and device is LoadBalancer:
		return (device as LoadBalancer).auto_help_text()
	return device.help_text()


func _draw_help_overlay() -> void:
	var g := grid()
	PixelUI.cells(self, 2, 21, g.x - 4, g.y - 23, Color(0.04, 0.05, 0.07, 0.92))
	var heading := "Auto scaling" if _help_mode == "auto" else "How it works"
	PixelUI.text(self, heading, Vector2(8, 25), 1, PixelUI.GREEN)
	var y := 35
	for line in PixelUI.wrap(_active_help_text(), g.x - 16):
		PixelUI.text(self, line, Vector2(8, y), 1, Color.WHITE)
		y += 8
	PixelUI.text(self, "Tap ? to close", Vector2(8, g.y - 10), 1, PixelUI.DIM)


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

	_caption("memory", Vector2(6, 46), caption)
	var memory := maxf(server.memory_mb(), 1.0)
	var used := server.used_memory_mb()
	var meter := Rect2i(16, 53, 96, 8)
	PixelUI.cells(self, meter.position.x, meter.position.y, meter.size.x, meter.size.y, TRACK)
	PixelUI.cells(self, meter.position.x, meter.position.y, roundi(meter.size.x * clampf(used / memory, 0.0, 1.0)), meter.size.y, DATA)
	var risky := used / memory > 0.85
	PixelUI.text(self, "%.1f/%dGB" % [used / Server.MB_PER_GB, server.memory_gb()], Vector2(116, 54), 1, PartVisuals.RED if risky else Color.WHITE)

	_caption("waiting", Vector2(6, 64), caption)
	var waiting := server.queue.size()
	var full := float(waiting) / Server.WAIT_LINE
	var lit := PartVisuals.GREEN if full < 0.5 else (PartVisuals.AMBER if full < 0.85 else PartVisuals.RED)
	for i in Server.WAIT_LINE:
		PixelUI.cells(self, 7 + i * 6, 71, 4, 4, lit if i < waiting else OFF)
	_draw_drops(Vector2i(124, 71), server.dropped, caption)

	_caption("cores", Vector2(6, 86), caption)
	var rows := 1 if server.cpu.cores <= 4 else 2
	for i in server.cpu.cores:
		var at := Vector2(11 + (i % 4) * 12, 101 + (floori(i / 4.0) * 2 - rows + 1) * 5)
		PixelUI.icon(self, &"chip", at, 1, PartVisuals.GREEN if i < server.busy_cores() else OFF)
	_caption("parts", Vector2(62, 86), caption)
	var cpu_card := Rect2i(62, 93, 40, 18)
	PixelUI.box(self, cpu_card, Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.04))
	PixelUI.icon(self, &"chip", Vector2(cpu_card.position.x + 8, cpu_card.get_center().y), 1, PartVisuals.GREEN)
	for i in maxi(1, roundi(server.cpu.clock_ghz)):
		PixelUI.icon(self, &"bolt", Vector2(cpu_card.position.x + 19 + i * 7, cpu_card.get_center().y), 1, PartVisuals.AMBER)
	var ram_card := Rect2i(106, 93, GRID.x - 112, 18)
	PixelUI.box(self, ram_card, Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.04))
	for i in Server.RAM_SLOTS:
		var stick: RAMPart = server.ram_slots[i]
		var x := ram_card.position.x + 3 + i * 10
		if stick:
			PixelUI.cells(self, x, ram_card.position.y + 4, 2, 10, PartVisuals.ram_color(stick.gb))
			PixelUI.text(self, str(stick.gb), Vector2(x + 3, ram_card.position.y + 7), 1, Color.WHITE)
		else:
			PixelUI.cells(self, x, ram_card.position.y + 4, 2, 10, OFF)

	_draw_coins(server, 117)

	if not server.alive:
		PixelUI.cells(self, 2, 22, GRID.x - 4, SERVER_GRID.y - 24, Color(0, 0, 0, 0.7))
		PixelUI.icon(self, &"power", Vector2(GRID.x / 2.0, 56), 4, PartVisuals.RED)
		PixelUI.text_centered(self, server.down_reason, Vector2(GRID.x / 2.0, 78), 2, PartVisuals.RED)


func _draw_coins(server: Server, y: int) -> void:
	PixelUI.cells(self, 4, y - 2, GRID.x - 8, 1, Color(1, 1, 1, 0.12))
	var earned := server.earn_rate() - server.upkeep() / 60.0
	PixelUI.icon(self, &"coin", Vector2(10, y + 5), 1, PixelUI.GOLD)
	var value := "%+.1f" % earned
	PixelUI.text(self, value, Vector2(17, y + 2), 1, PixelUI.GOLD if earned > 0.0 else PartVisuals.RED)
	PixelUI.text(self, "coins/sec", Vector2(20 + PixelUI.width(value), y + 2), 1, PixelUI.DIM)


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
