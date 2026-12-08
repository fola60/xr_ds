class_name Placeable
extends Node3D

@export var on_wall := true
@export var half_width := 0.5
@export var depth := 0.3
@export var handle_spot := Vector3(0, 0.01, 0.35)

var pinned := false
var placed := false
var home: Transform3D

var _handle := MoveHandle.new()

@onready var body: Node3D = get_parent()


func _enter_tree() -> void:
	add_to_group(&"placeables")


func _ready() -> void:
	home = body.transform
	_handle.placeable = self
	_handle.position = handle_spot
	add_child(_handle)


func go_home() -> void:
	body.transform = home


func height() -> float:
	return ((body.get_parent() as Node3D).global_transform * home.origin).y


func begin_drag() -> void:
	pinned = true
	placed = false
	_planner().scan()


func drag(from: Vector3, dir: Vector3) -> void:
	var planner := _planner()
	var point: Variant = planner.ray_point(from, dir)
	if point == null:
		return
	if on_wall and planner.has_walls():
		var spot: Variant = planner.wall_spot(self, point)
		if spot != null:
			body.global_transform = spot
		return
	var table: Variant = null if on_wall else planner.table_spot(self, point, false)
	if table != null:
		body.global_transform = table
		return
	body.global_position = Vector3(point.x, height(), point.z)
	if on_wall:
		var to_viewer: Vector3 = from - body.global_position
		to_viewer.y = 0.0
		if to_viewer.length() > 0.01:
			body.global_basis = Basis.looking_at(-to_viewer)


func end_drag() -> void:
	_planner().settle(self, body.global_position)


func _planner() -> RoomPlanner:
	return get_tree().get_first_node_in_group(&"room_planner")
