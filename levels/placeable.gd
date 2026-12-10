class_name Placeable
extends Node3D

@export var on_wall := true
@export var half_width := 0.5
@export var depth := 0.3

var pinned := false
var placed := false
var home: Transform3D

var grip: DeviceGrip

@onready var body: Node3D = get_parent()


func _enter_tree() -> void:
	add_to_group(&"placeables")


func _ready() -> void:
	home = body.transform
	if body is Device:
		grip = DeviceGrip.new()
		grip.placeable = self
		add_child(grip)


func go_home() -> void:
	body.transform = home


func height() -> float:
	return ((body.get_parent() as Node3D).global_transform * home.origin).y


func lift() -> void:
	pinned = true
	placed = false


func drop_at(point: Vector3) -> void:
	var planner := _planner()
	planner.scan()
	planner.settle(self, point)


func _planner() -> RoomPlanner:
	return get_tree().get_first_node_in_group(&"room_planner")
