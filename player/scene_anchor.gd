class_name SceneAnchor
extends Node3D

var labels := PackedStringArray()
var rect: Rect2
var box: AABB


func setup_scene(entity: Object) -> void:
	for label: String in entity.get_semantic_labels():
		labels.append(label.to_lower())
	rect = entity.get_bounding_box_2d()
	box = entity.get_bounding_box_3d()
	add_to_group(&"scene_anchors")


func is_a(label: String) -> bool:
	return label in labels


func is_tracked() -> bool:
	var anchor := get_parent() as XRNode3D
	return anchor == null or anchor.get_has_tracking_data()


func corners() -> PackedVector3Array:
	var points := PackedVector3Array()
	if box.has_volume():
		for i in 8:
			points.append(global_transform * box.get_endpoint(i))
	else:
		points = rect_corners()
	return points


func rect_corners() -> PackedVector3Array:
	var points := PackedVector3Array()
	if rect.has_area():
		for c: Vector2 in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
			points.append(global_transform * Vector3(c.x, c.y, 0.0))
	return points
