class_name ServerPreview
extends Node3D

const CPU_GLOW := Vector3(0.08, 0.055, 0.08)
const RAM_GLOW := Vector3(0.08, 0.045, 0.12)
const BADGE_HEIGHT := -0.1

static var _ghost_mat: StandardMaterial3D
static var _old_mat: StandardMaterial3D

var part: ServerPart
var ok := false

var _ghosted: Array[MeshInstance3D] = []
var _marked: Array[MeshInstance3D] = []
var _glow := MeshInstance3D.new()
var _glow_mat := StandardMaterial3D.new()
var _badge := CanvasQuad.new()
var _badge_view := PreviewBadgeView.new()
var _time := 0.0

@onready var _server: Server = get_parent()


func _ready() -> void:
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow.mesh = BoxMesh.new()
	_glow.material_override = _glow_mat
	add_child(_glow)
	add_child(_badge)
	_badge.setup(_badge_view, Vector2i(360, 140), Vector2(0.5, 0.5 * 140 / 360.0), true)
	_badge.position.y = BADGE_HEIGHT
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	var color := PartVisuals.GREEN if ok else PartVisuals.RED
	color.a = 0.25 + 0.12 * sin(_time * 6.0)
	_glow_mat.albedo_color = color


func show_part(next: ServerPart, accepted: bool) -> void:
	part = next
	ok = accepted
	_time = 0.0
	visible = true
	set_process(true)
	var model: Node3D = _server.get_node("Model")
	if part is CPUPart:
		_glow_at(_find(model, "Cpu").global_position, CPU_GLOW)
		_badge_view.show_change(&"cpu", Server.capacity_of(_server.cpu), Server.capacity_of(part as CPUPart), ok)
	elif part is RAMPart:
		var middle := (_find(model, "RamSlot1").global_position + _find(model, "RamSlot4").global_position) / 2.0
		_glow_at(middle, RAM_GLOW)
		_badge_view.show_change(&"ram", _server.ram.gb * Server.QUEUE_PER_GB, (part as RAMPart).gb * Server.QUEUE_PER_GB, ok)


func clear() -> void:
	part = null
	visible = false
	set_process(false)
	_unmark()


func decorate(model: Node3D) -> void:
	_unmark()
	if part == null or not ok:
		return
	if part is CPUPart:
		_decorate_cpu(model, _server.cpu, part as CPUPart)
	elif part is RAMPart:
		_decorate_ram(model, _server.ram, part as RAMPart)


func _decorate_cpu(model: Node3D, old: CPUPart, new: CPUPart) -> void:
	var old_sink := _sink(model, old)
	var new_sink := _sink(model, new)
	_mark_tree(old_sink)
	if new_sink != old_sink:
		new_sink.visible = true
		_ghost_tree(new_sink)
	for i in 2:
		var light: MeshInstance3D = _find(model, "CoreLight%d" % (i + 1))
		if i >= old.cores and i < new.cores:
			light.visible = true
			light.material_override = _ghost()
		elif i >= new.cores and i < old.cores:
			_mark(light)


func _decorate_ram(model: Node3D, old: RAMPart, new: RAMPart) -> void:
	for i in 4:
		var stick := _find(model, "RamStick%d" % (i + 1))
		if i < old.gb:
			_mark_tree(stick)
		elif i < new.gb:
			stick.visible = true
			_ghost_tree(stick)
	var old_slots := old.gb * Server.QUEUE_PER_GB
	var new_slots := new.gb * Server.QUEUE_PER_GB
	for i in maxi(old_slots, new_slots):
		var led: MeshInstance3D = _find(model, "QueueLed%d" % (i + 1))
		if led == null:
			break
		if i >= old_slots:
			led.visible = true
			led.material_override = _ghost()
		elif i >= new_slots:
			_mark(led)


func _glow_at(point: Vector3, box: Vector3) -> void:
	(_glow.mesh as BoxMesh).size = box
	_glow.global_position = point + Vector3.UP * box.y / 2.0


func _sink(model: Node3D, cpu: CPUPart) -> Node3D:
	return _find(model, "Heatsink2GHz" if cpu.clock_ghz >= 2.0 else "Heatsink1GHz")


func _find(model: Node3D, node_name: String) -> Node3D:
	return model.find_child(node_name, true, false) as Node3D


func _mark_tree(node: Node) -> void:
	for mesh in _meshes(node):
		_mark(mesh)


func _mark(mesh: MeshInstance3D) -> void:
	mesh.material_overlay = _old()
	_marked.append(mesh)


func _ghost_tree(node: Node) -> void:
	for mesh in _meshes(node):
		mesh.material_override = _ghost()
		_ghosted.append(mesh)


func _unmark() -> void:
	for mesh in _marked:
		if is_instance_valid(mesh):
			mesh.material_overlay = null
	for mesh in _ghosted:
		if is_instance_valid(mesh):
			mesh.material_override = null
	_marked.clear()
	_ghosted.clear()


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		found.append(node)
	for child in node.get_children():
		found.append_array(_meshes(child))
	return found


static func _ghost() -> StandardMaterial3D:
	if _ghost_mat == null:
		_ghost_mat = _overlay(Color(0.4, 0.9, 1.0, 0.45))
	return _ghost_mat


static func _old() -> StandardMaterial3D:
	if _old_mat == null:
		_old_mat = _overlay(Color(1.0, 0.65, 0.1, 0.5))
	return _old_mat


static func _overlay(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat
