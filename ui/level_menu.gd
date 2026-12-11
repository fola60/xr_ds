class_name LevelMenu
extends Node3D
## floating menu panel for intro pause controls level select win and game over screens

signal resumed
signal restarted
signal level_chosen(index: int)
signal next_chosen

enum Page { PAUSE, LEVELS, WON, LOST, INTRO, CONTROLS }

const PIXELS := Vector2i(760, 500)
const GRID := Vector2i(190, 125)
const WIDTH := 0.8
const AHEAD := 1.4
const BELOW_HEAD := 0.0
const FOLLOW := 6.0
const TRACK_TIME := 3.0

var _view := _View.new()
var _head: Node3D
var _surface := PressableSurface.new()
var _snapped := false
var _track_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	var meters := Vector2(WIDTH, WIDTH * PIXELS.y / PIXELS.x)
	var quad := CanvasQuad.new()
	add_child(quad)
	quad.setup(_view, PIXELS, meters)
	_surface.layer = PressableSurface.MENU_LAYER
	add_child(_surface)
	_surface.setup(meters, Vector2(PIXELS))
	_surface.pressed.connect(_on_pressed)
	_surface.hovered.connect(_view.hover)
	visible = false
	close()


static func clock(seconds: float) -> String:
	var whole := ceili(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


## opens the menu in front of the head and tracks for three seconds before locking
func open(head: Node3D, current: int, page := Page.PAUSE, detail := "") -> void:
	_head = head
	_view.current = current
	_view.page = page
	_view.back_to = page
	_view.detail = detail
	global_position = _spot()
	look_at(head.global_position, Vector3.UP, true)
	_snapped = not XRMode.is_xr or head.global_position.y > 0.5
	_track_left = TRACK_TIME
	visible = true
	_surface.set_enabled(true)
	Sfx.play(&"menu_open")


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(_head):
		return
	if not _snapped:
		if _head.global_position.y > 0.5:
			global_position = _spot()
			look_at(_head.global_position, Vector3.UP, true)
			_snapped = true
			_track_left = TRACK_TIME
		return
	if _track_left <= 0.0:
		return
	_track_left -= delta
	global_position = global_position.lerp(_spot(), minf(1.0, delta * FOLLOW))
	look_at(_head.global_position, Vector3.UP, true)


func _spot() -> Vector3:
	var forward := -_head.global_basis.z
	forward.y = clampf(forward.y, -0.45, 0.45)
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	return _head.global_position + forward * AHEAD + Vector3.DOWN * BELOW_HEAD


func close() -> void:
	if visible:
		Sfx.play(&"menu_close")
	visible = false
	_surface.set_enabled(false)


func _on_pressed(at: Vector2) -> void:
	var action: Variant = _view.action_at(at)
	match action:
		&"resume", &"start":
			resumed.emit()
		&"restart":
			restarted.emit()
		&"next":
			next_chosen.emit()
		&"levels":
			_view.page = Page.LEVELS
		&"controls":
			_view.page = Page.CONTROLS
		&"back":
			_view.page = _view.back_to
		_:
			if action is int:
				level_chosen.emit(action)


class _View extends Control:
	var page := Page.PAUSE
	var back_to := Page.PAUSE
	var current := 0
	var detail := ""

	var _buttons: Array[Dictionary] = []
	var _hover := Vector2(-1, -1)
	var _hover_frames := 99

	func hover(at: Vector2) -> void:
		_hover = at
		_hover_frames = 0

	func action_at(at: Vector2) -> Variant:
		for b in _buttons:
			if b.rect.has_point(at):
				return b.action
		return null

	func _process(_delta: float) -> void:
		_hover_frames += 1
		queue_redraw()

	func _draw() -> void:
		_buttons.clear()
		PixelUI.box(self, Rect2i(Vector2i.ZERO, GRID), Color(1, 1, 1, 0.55), Color(0.05, 0.06, 0.08, 0.88))
		match page:
			Page.PAUSE:
				_draw_header("Paused", PixelUI.LINE, 2)
				_draw_choices(["Resume", "Restart", "Levels", "Controls"], [&"resume", &"restart", &"levels", &"controls"], [&"play", &"round_robin", &"grid", &"help"], 34)
			Page.WON:
				var top := _draw_header("You win", PixelUI.GREEN, 3)
				if current + 1 < Progress.LEVELS.size():
					_draw_choices(["Next", "Replay", "Levels"], [&"next", &"restart", &"levels"], [&"play", &"round_robin", &"grid"], top)
				else:
					_draw_choices(["Replay", "Levels"], [&"restart", &"levels"], [&"round_robin", &"grid"], top)
			Page.LOST:
				var top := _draw_header("Game over", PartVisuals.RED, 3)
				_draw_choices(["Retry", "Levels"], [&"restart", &"levels"], [&"round_robin", &"grid"], top)
			Page.INTRO:
				var title: String = Progress.LEVELS[current].title if Progress.endless(current) else "Level %d · %s" % [current + 1, Progress.LEVELS[current].title]
				var top := _draw_header(title, PixelUI.LINE, 2)
				_draw_choices(["Start", "Controls", "Levels"], [&"start", &"controls", &"levels"], [&"play", &"help", &"grid"], top)
			Page.LEVELS:
				_draw_levels()
			Page.CONTROLS:
				_draw_controls()

	func _draw_header(title: String, color: Color, scale: int) -> int:
		PixelUI.text(self, title, Vector2(8, 6), scale, color)
		if page == Page.WON:
			_draw_stars(GameState.stars(), Vector2(16 + PixelUI.width(title, scale), 6 + scale * 2.5), 2)
		var y := 6 + scale * 5 + 4
		if page != Page.INTRO:
			PixelUI.text(self, Progress.LEVELS[current].title if Progress.endless(current) else "Level %d · %s" % [current + 1, Progress.LEVELS[current].title], Vector2(8, y), 1, PixelUI.DIM)
			y += 10
		if page != Page.PAUSE and not detail.is_empty():
			var parts := detail.split("\n")
			for i in parts.size():
				var shade: Color = Color.WHITE if page == Page.INTRO and i == 0 else (PixelUI.DIM if page == Page.INTRO else (color if i == 0 else (Color.WHITE if i == 1 else PixelUI.DIM)))
				for line in _wrap(parts[i], 174):
					PixelUI.text(self, line, Vector2(8, y), 1, shade)
					y += 8
				y += 2
		return y + 2

	func _wrap(text: String, cells: int) -> PackedStringArray:
		var lines := PackedStringArray()
		var line := ""
		for word in text.split(" "):
			var next := word if line.is_empty() else line + " " + word
			if PixelUI.width(next) > cells and not line.is_empty():
				lines.append(line)
				line = word
			else:
				line = next
		lines.append(line)
		return lines

	func _draw_choices(labels: Array, actions: Array, icons: Array, top: int) -> void:
		var height := clampi(121 - top, 40, 70)
		var gap := 5
		var w := (174 - gap * (labels.size() - 1)) / labels.size()
		for i in labels.size():
			var area := Rect2i(8 + i * (w + gap), top, w, height)
			var color := PixelUI.GREEN if i == 0 else PixelUI.LINE
			_button(area, actions[i], color)
			PixelUI.icon(self, icons[i], Vector2(area.get_center()) + Vector2(0, -6), 3 if height >= 60 and w >= 50 else 2, color)
			PixelUI.text_centered(self, labels[i], Vector2(area.get_center().x, area.end.y - 11), 1, color)

	func _draw_controls() -> void:
		var back := Rect2i(6, 4, 16, 16)
		_button(back, &"back", PixelUI.LINE)
		PixelUI.icon(self, &"back", Vector2(back.get_center()), 2, PixelUI.LINE)
		PixelUI.text(self, "Quest Controls", Vector2(28, 7), 2, PixelUI.LINE)
		PixelUI.cells(self, 6, 23, 178, 1, Color(1, 1, 1, 0.15))
		var rows := [
			["GRIP (SIDE)", "Grab items, parts, cables & buy"],
			["TRIGGER (INDEX)", "Press buttons & ? help icons"],
			["B / Y BUTTON", "Hold 1s to restart level"],
			["MENU (LEFT)", "Pause & open level menu"],
			["META (HOLD)", "Recenter the room"],
			["LEFT WRIST", "Tilt wrist to check watch"],
			["HAND PINCH", "Pinch fingers to grab & press"],
		]
		var y := 28
		for row: Array in rows:
			PixelUI.text(self, row[0], Vector2(8, y), 1, PixelUI.GOLD)
			PixelUI.text(self, row[1], Vector2(74, y), 1, Color.WHITE)
			y += 13

	func _draw_levels() -> void:
		var back := Rect2i(6, 4, 16, 16)
		_button(back, &"back", PixelUI.LINE)
		PixelUI.icon(self, &"back", Vector2(back.get_center()), 2, PixelUI.LINE)
		PixelUI.text(self, "Levels", Vector2(28, 7), 2, PixelUI.LINE)
		for i in Progress.LEVELS.size():
			var area := Rect2i(5 + (i % 4) * 46, 28 + floori(i / 4.0) * 48, 43, 44)
			var title: String = Progress.LEVELS[i].title
			var color := PixelUI.GREEN if i == current else PixelUI.LINE
			_button(area, i, color)
			if Progress.endless(i):
				PixelUI.icon(self, &"endless", Vector2(area.get_center()) + Vector2(0, -9), 2, color)
				PixelUI.text_centered(self, title, Vector2(area.get_center().x, area.end.y - 9), 1, color)
				if Progress.best_time() > 0.0:
					PixelUI.text_centered(self, LevelMenu.clock(Progress.best_time()), Vector2(area.get_center().x, area.position.y + 25), 1, PartVisuals.AMBER)
				continue
			PixelUI.text_centered(self, str(i + 1), Vector2(area.get_center().x, area.position.y + 6), 3, color)
			PixelUI.text_centered(self, title, Vector2(area.get_center().x, area.end.y - 9), 1, color)
			if Progress.done(i):
				_draw_stars(Progress.stars(i), Vector2(area.get_center().x - 9, area.position.y + 27), 1)

	func _draw_stars(count: int, left_center: Vector2, scale: int) -> void:
		for i in GameState.STAR_SHARES.size() + 1:
			PixelUI.icon(self, &"star", left_center + Vector2(i * 9 * scale + 3.5 * scale, 0), scale, PartVisuals.AMBER if i < count else Color(PixelUI.DIM, 0.5))

	func _button(area: Rect2i, action: Variant, color: Color) -> void:
		var r := PixelUI.rect(area)
		var lit := _hover_frames < 3 and r.has_point(_hover)
		PixelUI.box(self, area, color, Color(color, 0.22 if lit else 0.08))
		_buttons.append({"rect": r, "action": action})
