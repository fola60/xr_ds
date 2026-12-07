class_name SceneAnchor
extends Node3D

var rect: Rect2


func setup_scene(entity: Object) -> void:
	for label: String in entity.get_semantic_labels():
		if label.to_lower() == "wall_face":
			rect = entity.get_bounding_box_2d()
			add_to_group(&"walls")
