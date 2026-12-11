class_name HelpButton
extends Node3D
## A small circular '?' icon in 3D space that toggles a friendly explanation card.

const BADGE_GRID := Vector2i(16, 16)
const BADGE_SIZE := 0.065
const CARD_WIDTH := 0.42
const CARD_COLS := 148
const CARD_PAD := 8
const LINE_STEP := 8

static var _active: HelpButton

var title := ""
var body := ""
var billboard := false
var card_offset := Vector3(0.0, 0.14, 0.02)

var _open := false
var _badge_view := _BadgeView.new()
var _badge_quad := CanvasQuad.new()
var _badge_surface := PressableSurface.new()
var _card_node := Node3D.new()
var _card_view := _CardView.new()
var _card_quad := CanvasQuad.new()
var _card_surface := PressableSurface.new()


func _init(for_title := "", for_body := "", is_billboard := false, offset := Vector3(0.0, 0.14, 0.02)) -> void:
	title = for_title
	body = for_body
	billboard = is_billboard
	card_offset = offset


func _ready() -> void:
	var badge_meters := Vector2(BADGE_SIZE, BADGE_SIZE)
	add_child(_badge_quad)
	_badge_quad.setup(_badge_view, BADGE_GRID * PixelUI.DOT, badge_meters, false, true)
	add_child(_badge_surface)
	_badge_surface.setup(badge_meters, Vector2(BADGE_GRID * PixelUI.DOT))
	_badge_surface.pressed.connect(_toggle)
	_badge_surface.hovered.connect(_badge_view.hover)
	_badge_surface.set_enabled(true)

	_card_view.title = title
	_card_view.body = body
	var card_grid := _card_view.grid()
	var card_meters := Vector2(CARD_WIDTH, CARD_WIDTH * card_grid.y / card_grid.x)
	_card_node.position = card_offset
	_card_node.visible = false
	add_child(_card_node)
	_card_node.add_child(_card_quad)
	_card_quad.setup(_card_view, card_grid * PixelUI.DOT, card_meters, false, true)
	_card_node.add_child(_card_surface)
	_card_surface.setup(card_meters, Vector2(card_grid * PixelUI.DOT))
	_card_surface.pressed.connect(func(_at: Vector2) -> void: close())
	_card_surface.set_enabled(false)


func _process(_delta: float) -> void:
	if not billboard:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var face := camera.global_position
	face.y = maxf(face.y, global_position.y)
	if face.distance_to(global_position) > 0.01:
		look_at(face, Vector3.UP, true)


func _toggle(_at: Vector2) -> void:
	if _open:
		close()
	else:
		open()


func open() -> void:
	if _active and is_instance_valid(_active) and _active != self:
		_active.close()
	_active = self
	_open = true
	_badge_view.active = true
	_badge_view.queue_redraw()
	_card_node.visible = true
	_card_surface.set_enabled(true)
	_card_view.queue_redraw()


func close() -> void:
	if _active == self:
		_active = null
	_open = false
	_badge_view.active = false
	_badge_view.queue_redraw()
	_card_node.visible = false
	_card_surface.set_enabled(false)


class _BadgeView extends Control:
	var active := false
	var _hover_frames := 99

	func hover(_at: Vector2) -> void:
		_hover_frames = 0

	func _process(_delta: float) -> void:
		if _hover_frames < 4:
			_hover_frames += 1
			queue_redraw()

	func _draw() -> void:
		var lit := _hover_frames < 3
		var color := PixelUI.GREEN if active else (Color.WHITE if lit else PixelUI.LINE)
		var fill := Color(color, 0.28 if active else (0.2 if lit else 0.1))
		PixelUI.circle(self, Vector2(8, 8), 6.5, color, Color(0.06, 0.07, 0.09, 0.75).blend(fill))
		PixelUI.icon(self, &"help", Vector2(8, 8), 1, color)


class _CardView extends Control:
	var title := ""
	var body := ""

	func grid() -> Vector2i:
		var lines := PixelUI.wrap(body, CARD_COLS - CARD_PAD * 2)
		return Vector2i(CARD_COLS, 24 + lines.size() * LINE_STEP + 10)

	func _draw() -> void:
		var g := grid()
		PixelUI.box(self, Rect2i(Vector2i.ZERO, g), Color(1, 1, 1, 0.7), Color(0.05, 0.06, 0.08, 0.92))
		PixelUI.text(self, title, Vector2(CARD_PAD, 6), 2, PixelUI.GREEN)
		PixelUI.icon(self, &"cross", Vector2(g.x - 10, 10), 1, PixelUI.DIM)
		PixelUI.cells(self, 4, 20, g.x - 8, 1, Color(1, 1, 1, 0.15))
		var y := 25
		for line in PixelUI.wrap(body, CARD_COLS - CARD_PAD * 2):
			PixelUI.text(self, line, Vector2(CARD_PAD, y), 1, Color.WHITE)
			y += LINE_STEP
