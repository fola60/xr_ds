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
	if body is Device or body is UserDoor or body is Store:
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
	if body is UserDoor or body is Store:
		var wall: Variant = planner.wall_spot(self, point)
		if wall != null and Vector2(wall.origin.x - point.x, wall.origin.z - point.z).length() <= 0.6:
			body.global_transform = wall
		placed = true
		XRMode.room_fixtures[body.name] = body.global_transform
		XRMode.manual_fixtures[body.name] = true
		return
	planner.settle(self, point)


func _planner() -> RoomPlanner:
	return get_tree().get_first_node_in_group(&"room_planner")
