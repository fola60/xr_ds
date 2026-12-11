class_name RamGrip
extends Area3D
## One RAM slot of a server. Grabbing it pulls the stick out as a part card.

const CARD := preload("res://store/part_card.tscn")
const SIZE := Vector3(0.016, 0.15, 0.1)

var index := 0

var _shape := CollisionShape3D.new()

@onready var _server: Server = get_parent()


func _ready() -> void:
	collision_layer = DeviceGrip.LAYER
	collision_mask = 0
	monitoring = false
	_shape.shape = BoxShape3D.new()
	(_shape.shape as BoxShape3D).size = SIZE
	_shape.position = Vector3(0.0, SIZE.y / 2.0 - 0.01, -0.015)
	add_child(_shape)


func set_filled(on: bool) -> void:
	_shape.disabled = not on


func grab(_by: Holder) -> Holdable:
	var part := _server.remove_ram(index)
	if part == null:
		return null
	var card: PartCard = CARD.instantiate()
	card.part = part
	get_tree().current_scene.add_child(card)
	card.global_position = _shape.global_position
	return card
