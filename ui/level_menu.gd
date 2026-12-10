class_name LevelMenu
extends Node3D

signal resumed
signal restarted
signal level_chosen(index: int)
signal next_chosen

enum Page { PAUSE, LEVELS, WON, LOST }

const PIXELS := Vector2i(760, 500)
const WIDTH := 0.8
const AHEAD := 0.9
const BELOW_HEAD := 0.12

var _view := _View.new()
var _surface := PressableSurface.new()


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


func open(head: Node3D, current: int, page := Page.PAUSE, detail := "") -> void:
	_view.current = current
	_view.page = page
	_view.back_to = page
	_view.detail = detail
	var forward := -head.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	global_position = head.global_position + forward * AHEAD + Vector3.DOWN * BELOW_HEAD
	look_at(head.global_position, Vector3.UP, true)
	visible = true
	_surface.set_enabled(true)
	Sfx.play(&"menu_open")


func close() -> void:
	if visible:
		Sfx.play(&"menu_close")
	visible = false
	_surface.set_enabled(false)


func _on_pressed(at: Vector2) -> void:
	var action: Variant = _view.action_at(at)
	match action:
		&"resume":
			resumed.emit()
		&"restart":
			restarted.emit()
		&"next":
			next_chosen.emit()
		&"levels":
			_view.page = Page.LEVELS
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
		match page:
			Page.PAUSE:
				_draw_header("Paused", PixelUI.LINE, 2)
				_draw_choices(["Resume", "Restart", "Levels"], [&"resume", &"restart", &"levels"], [&"play", &"round_robin", &"grid"], 34)
			Page.WON:
				_draw_header("You win", PixelUI.GREEN, 3)
				if current + 1 < Progress.LEVELS.size():
					_draw_choices(["Next", "Replay", "Levels"], [&"next", &"restart", &"levels"], [&"play", &"round_robin", &"grid"], 44)
				else:
					_draw_choices(["Replay", "Levels"], [&"restart", &"levels"], [&"round_robin", &"grid"], 44)
			Page.LOST:
				_draw_header("Game over", PartVisuals.RED, 3)
				_draw_choices(["Retry", "Levels"], [&"restart", &"levels"], [&"round_robin", &"grid"], 44)
			Page.LEVELS:
				_draw_levels()

	func _draw_header(title: String, color: Color, scale: int) -> void:
		PixelUI.text(self, title, Vector2(8, 6), scale, color)
		var line := 6 + scale * 5 + 4
		PixelUI.text(self, "Level %d · %s" % [current + 1, Progress.LEVELS[current].title], Vector2(8, line), 1, PixelUI.DIM)
		if page != Page.PAUSE and not detail.is_empty():
			PixelUI.text(self, detail, Vector2(8, line + 9), 1, color)

	func _draw_choices(labels: Array, actions: Array, icons: Array, top: int) -> void:
		for i in labels.size():
			var area := Rect2i(8 + i * 60, top, 54, 70)
			var color := PixelUI.GREEN if i == 0 else PixelUI.LINE
			_button(area, actions[i], color)
			PixelUI.icon(self, icons[i], Vector2(area.get_center()) + Vector2(0, -8), 3, color)
			PixelUI.text_centered(self, labels[i], Vector2(area.get_center().x, area.end.y - 14), 1, color)

	func _draw_levels() -> void:
		var back := Rect2i(6, 4, 16, 16)
		_button(back, &"back", PixelUI.LINE)
		PixelUI.icon(self, &"back", Vector2(back.get_center()), 2, PixelUI.LINE)
		PixelUI.text(self, "Levels", Vector2(28, 7), 2, PixelUI.LINE)
		var open := Progress.unlocked()
		for i in Progress.LEVELS.size():
			var area := Rect2i(5 + (i % 4) * 46, 28 + floori(i / 4.0) * 48, 43, 44)
			var title: String = Progress.LEVELS[i].title
			if i > open:
				PixelUI.box(self, area, Color(PixelUI.DIM, 0.3), Color(1, 1, 1, 0.02))
				PixelUI.icon(self, &"lock", Vector2(area.get_center()) + Vector2(0, -6), 2, PixelUI.DIM)
				PixelUI.text_centered(self, title, Vector2(area.get_center().x, area.end.y - 9), 1, PixelUI.DIM)
				continue
			var color := PixelUI.GREEN if i == current else PixelUI.LINE
			_button(area, i, color)
			PixelUI.text_centered(self, str(i + 1), Vector2(area.get_center().x, area.position.y + 6), 3, color)
			PixelUI.text_centered(self, title, Vector2(area.get_center().x, area.end.y - 9), 1, color)
			if Progress.done(i):
				PixelUI.icon(self, &"tick", Vector2(area.end.x - 7, area.position.y + 6), 1, PixelUI.GREEN)

	func _button(area: Rect2i, action: Variant, color: Color) -> void:
		var r := PixelUI.rect(area)
		var lit := _hover_frames < 3 and r.has_point(_hover)
		PixelUI.box(self, area, color, Color(color, 0.22 if lit else 0.08))
		_buttons.append({"rect": r, "action": action})
