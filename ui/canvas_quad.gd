class_name CanvasQuad
extends MeshInstance3D

var viewport: SubViewport
var _on_demand := false


## On demand quads only re-render when their view redraws.
func setup(view: Control, pixels: Vector2i, meters: Vector2, billboard := false, on_demand := false) -> void:
	_on_demand = on_demand
	if on_demand:
		view.draw.connect(_update_mode)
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
		var on := SubViewport.UPDATE_ONCE if _on_demand else SubViewport.UPDATE_ALWAYS
		viewport.render_target_update_mode = on if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


func resize(pixels: Vector2i, meters: Vector2) -> void:
	viewport.size = pixels
	for view: Control in viewport.get_children():
		view.size = Vector2(pixels)
	(mesh as QuadMesh).size = meters
