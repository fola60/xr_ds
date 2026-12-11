class_name WaveBanner
extends Node3D
## floating hud banner showing upcoming and active traffic waves that locks after three seconds

const GRID := Vector2i(164, 52)
const CELL := 0.0032
const AHEAD := 1.6
const RAISE := 0.04
const FOLLOW := 6.0
const TRACK_TIME := 3.0
const AFTER := 3.0
const FADE := 1.0
const POP := 0.35
const TICKS := 3

var level: Level

var _view := _View.new()
var _quad := CanvasQuad.new()
var _live: Dictionary = {}
var _after_left := 0.0
var _alpha := 0.0
var _pop := 0.0
var _second := 0
var _track_left := 0.0


static func rate_text(rate: float) -> String:
	return ("%.1f" % snappedf(rate, 0.5)).trim_suffix(".0")


func _init(for_level: Level) -> void:
	level = for_level


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	add_child(_quad)
	_quad.setup(_view, GRID * PixelUI.DOT, Vector2(GRID) * CELL, false, true)
	visible = false


func _process(delta: float) -> void:
	if get_tree().paused or level.done:
		visible = false
		return
	var event: Dictionary = {} if level.events.is_empty() else level.events[0]
	var on: bool = not event.is_empty() and event.wait <= 0.0
	if on and not is_same(event, _live):
		_live = event
		_pop = POP
	elif not on and not _live.is_empty():
		_live = {}
		_after_left = AFTER + FADE
	_after_left -= delta
	_pop = maxf(0.0, _pop - delta)
	var target := 1.0
	if on:
		_show_live(event)
	elif not event.is_empty() and event.wait <= Level.WARN:
		_show_countdown(event)
	elif _after_left > 0.0:
		_view.set_state("Traffic normal", PartVisuals.GREEN, "", [["Back to %s requests/sec" % rate_text(level.door.rate), Color.WHITE]])
		target = clampf(_after_left / FADE, 0.0, 1.0)
	else:
		target = 0.0
	_alpha = move_toward(_alpha, target, delta * 4.0) if target > _alpha else target
	if _alpha <= 0.0:
		visible = false
		return
	(_quad.material_override as StandardMaterial3D).albedo_color.a = _alpha
	_follow(delta)


func capacity() -> float:
	var total := 0.0
	for s in level.servers():
		if s.alive and not s.draining:
			total += s.capacity()
	return total


func _show_countdown(event: Dictionary) -> void:
	var second := ceili(event.wait)
	if second != _second and (second <= TICKS or _alpha == 0.0):
		Sfx.play(&"beep")
	_second = second
	var beat := 1.0 if event.wait > TICKS else 0.5
	var lit := fmod(event.wait, beat) > beat * 0.35
	var rate: float = event.get("rate", 0.0)
	var lines := []
	if rate > 0.0:
		lines.append(["%s requests/sec for %ds" % [rate_text(rate), roundi(event.get("lasts", event.left))], Color.WHITE])
	if event.has("detail"):
		lines.append([event.detail, Color.WHITE])
	_view.set_state("%s · %ds" % [event.get("heading", "Incoming traffic"), second], PartVisuals.AMBER if lit else PixelUI.DIM, event.text, lines)


func _show_live(event: Dictionary) -> void:
	var rate: float = event.get("rate", 0.0)
	var lines := []
	if rate > 0.0:
		lines.append(["%s requests/sec hitting your servers" % rate_text(rate), Color.WHITE])
	var detail: String = event.live.call() if event.has("live") else event.get("detail", "")
	if not detail.is_empty():
		lines.append([detail, Color.WHITE])
	var incoming := rate if rate > 0.0 else level.door.rate
	var color := PartVisuals.RED if incoming > capacity() or rate <= 0.0 else PartVisuals.AMBER
	_view.set_state("%s · %ds left" % [event.get("heading", "Traffic spike"), ceili(event.left)], color, event.text, lines)


func _follow(delta: float) -> void:
	var head := (level.get_node("Player") as Player).get_head()
	var offset := -head.global_basis.z * AHEAD + head.global_basis.y * RAISE
	var from := head.global_position
	if not visible:
		global_position = from + offset
		if absf(offset.normalized().y) < 0.98:
			look_at(from, Vector3.UP, true)
		visible = true
		_track_left = TRACK_TIME
	if _track_left > 0.0:
		_track_left -= delta
		var toward := global_position.lerp(from + offset, minf(1.0, delta * FOLLOW)) - from
		global_position = from + toward.normalized() * offset.length()
		if absf(toward.normalized().y) < 0.98:
			look_at(from, Vector3.UP, true)
	scale = Vector3.ONE * (1.0 + 0.3 * _pop / POP)


class _View extends Control:
	var heading := ""
	var color := Color.WHITE
	var title := ""
	var lines: Array = []

	func set_state(new_heading: String, new_color: Color, new_title: String, new_lines: Array) -> void:
		if [new_heading, new_color, new_title, new_lines] == [heading, color, title, lines]:
			return
		heading = new_heading
		color = new_color
		title = new_title
		lines = new_lines
		queue_redraw()

	func _draw() -> void:
		PixelUI.text_centered(self, heading, Vector2(GRID.x / 2.0, 3), 1, color)
		var y := 13
		if not title.is_empty():
			PixelUI.text_centered(self, title, Vector2(GRID.x / 2.0, y), 2, Color.WHITE)
			y += 13
		for line: Array in lines:
			PixelUI.text_centered(self, line[0], Vector2(GRID.x / 2.0, y), 1, line[1])
			y += 8
