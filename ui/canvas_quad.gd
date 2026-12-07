class_name CanvasQuad
extends MeshInstance3D

var viewport: SubViewport


func setup(view: Control, pixels: Vector2i, meters: Vector2, billboard := false) -> void:
	viewport = SubViewport.new()
	viewport.size = pixels
	viewport.transparent_bg = true
	viewport.disable_3d = true
	add_child(viewport)
	view.size = Vector2(pixels)
	viewport.add_child(view)

	var quad := QuadMesh.new()
	quad.size = meters
	mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = viewport.get_texture()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material_override = mat
	_update_mode()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_update_mode()


func _update_mode() -> void:
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
