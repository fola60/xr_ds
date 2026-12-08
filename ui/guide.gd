class_name Guide
extends Node3D

const PIXELS := Vector2i(1400, 800)
const BUBBLE_WIDTH := 1.4
const FONT_SIZE := 104
const BODY_HEIGHT := 0.27
const MODEL := preload("res://ui/models/genie.glb")
const FLOAT_SPEED := 2.5
const TYPE_RATE := 15.0
const START_MOVE := 0.6
const BELOW_HEAD := 0.7
const LOOK_ANGLE := 30.0
const SENTENCE_PAUSE := 1.5
const NEAR_USER := Vector2(-0.2, 1.8)
const NEAR_FOCUS := Vector2(1.2, 0.4)

@export var player: Player

var idle := 0.0

var _focus: Node3D
var _moving := false
var _shown := 0.0
var _read := 0.0
var _text := ""
var _sentences: Array[String] = [""]
var _sentence := 0
var _label := Label.new()
var _body := Node3D.new()
var _bubble := CanvasQuad.new()
var _anchor: Node3D
var _lift := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_body)
	_body.add_child(_make_model())
	_anchor = _body.find_child("Bubble", true, false)

	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(32)
	style.set_content_margin_all(24)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", style)
	_label.add_theme_color_override(&"font_color", Color.BLACK)
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = PIXELS.x - 48
	panel.add_child(_label)
	var view := VBoxContainer.new()
	view.alignment = BoxContainer.ALIGNMENT_END
	view.add_child(panel)

	var meters := Vector2(BUBBLE_WIDTH, BUBBLE_WIDTH * PIXELS.y / PIXELS.x)
	_lift = meters.y / 2.0
	add_child(_bubble)
	_bubble.setup(view, PIXELS, meters, true)


func say(text: String, focus: Node3D = null) -> void:
	if focus != _focus:
		idle = 0.0
	_focus = focus
	if text == _text:
		return
	idle = 0.0
	_text = text
	_sentences = [""]
	var found := RegEx.create_from_string("\\S.*?(?:[.!?]+(?=\\s|$)|$)").search_all(text)
	if found:
		_sentences.assign(found.map(func(m: RegExMatch) -> String: return m.get_string()))
	_sentence = 0
	_show(_sentences[0])


func _show(sentence: String) -> void:
	var same := 0
	while same < mini(sentence.length(), _label.text.length()) and sentence[same] == _label.text[same]:
		same += 1
	_shown = minf(_shown, same)
	_read = 0.0
	_label.text = sentence


func _process(delta: float) -> void:
	var goal := _goal()
	if global_position.distance_to(goal) > START_MOVE:
		_moving = true
	if _moving:
		global_position = global_position.lerp(goal, 1.0 - exp(-FLOAT_SPEED * delta))
		_moving = global_position.distance_to(goal) > 0.05
	elif _looked_at():
		_shown += delta * TYPE_RATE
		if _shown >= _label.text.length():
			_read += delta
		if _read > SENTENCE_PAUSE and _sentence < _sentences.size() - 1:
			_sentence += 1
			_show(_sentences[_sentence])
	_label.visible_characters = int(_shown)
	_bubble.visible = _shown >= 1.0
	idle = idle + delta if _sentence == _sentences.size() - 1 and _read > 0.0 and not _moving else 0.0
	_body.position.y = sin(Time.get_ticks_msec() * 0.002) * 0.04
	var head := player.get_head().global_position
	_body.look_at(Vector3(head.x, _body.global_position.y, head.z), Vector3.UP, true)
	_bubble.global_position = _anchor.global_position + Vector3.UP * _lift


func _looked_at() -> bool:
	var head := player.get_head()
	return (-head.global_basis.z).angle_to(_body.global_position - head.global_position) < deg_to_rad(LOOK_ANGLE)


func _goal() -> Vector3:
	var head := player.get_head().global_position
	var goal := head + player.get_forward() * NEAR_USER.y + player.get_forward().cross(Vector3.UP) * NEAR_USER.x
	if _focus:
		var toward := Vector3(head.x - _focus.global_position.x, 0.0, head.z - _focus.global_position.z).normalized()
		goal = _focus.global_position + toward * NEAR_FOCUS.y + toward.cross(Vector3.UP) * NEAR_FOCUS.x
	goal.y = head.y - BELOW_HEAD
	return goal


func _make_model() -> Node3D:
	var model: Node3D = MODEL.instantiate()
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		box = box.merge(_local_transform(model, mesh) * mesh.get_aabb())
	model.scale = Vector3.ONE * BODY_HEIGHT / box.size.y
	model.position = -box.get_center() * model.scale
	return model


func _local_transform(root: Node3D, node: Node3D) -> Transform3D:
	return Transform3D.IDENTITY if node == root else _local_transform(root, node.get_parent()) * node.transform
