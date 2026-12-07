extends Node

const FIRST_LEVEL := "res://levels/level_1.tscn"


func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(FIRST_LEVEL)
