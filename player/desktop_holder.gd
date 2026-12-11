class_name DesktopHolder
extends Holder

const REACH := 30.0
const HOLD_OFFSET := Vector3(0.25, -0.2, -0.7)
const DROP_LIFT := 0.12

var _dragging: DragSurface


func _process(delta: float) -> void:
	super(delta)
	if _dragging:
		var camera: Camera3D = get_parent()
		var mouse := get_viewport().get_mouse_position()
		_dragging.drag(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	elif held == null:
		var hit := _point(get_viewport().get_mouse_position())
		if hit and hit.collider is PressableSurface:
			hit.collider.hover(hit.position)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not event.pressed:
		if _dragging:
			_dragging.end_drag()
			_dragging = null
		return
	var hit := _point(event.position)
	if held:
		if hit:
			held.global_position = hit.position + hit.normal * DROP_LIFT
		drop()
	elif hit and hit.collider is PressableSurface:
		hit.collider.press(hit.position)
		if hit.collider is DragSurface:
			_dragging = hit.collider
	elif hit:
		try_grab(hit.collider)
	get_viewport().set_input_as_handled()


func _hold_transform() -> Transform3D:
	return global_transform.translated_local(HOLD_OFFSET)


func _find_target() -> DropTarget:
	var hit := _point(get_viewport().get_mouse_position())
	if hit.is_empty():
		return null
	var direct: DropTarget = null
	if hit.collider is DropTarget and hit.collider.responds_to(held):
		direct = hit.collider
	else:
		var query := PhysicsPointQueryParameters3D.new()
		query.position = hit.position + hit.normal * 0.02
		query.collide_with_areas = true
		query.collide_with_bodies = false
		for found in get_world_3d().direct_space_state.intersect_point(query, 8):
			if found.collider is DropTarget and found.collider.responds_to(held):
				direct = found.collider
				break
	if held is Plug and not (direct and direct.can_accept(held)):
		var near: Socket = (held as Plug).wiring.socket_near(held, hit.position)
		return near if near else direct
	return direct


func _point(screen_pos: Vector2) -> Dictionary:
	var camera: Camera3D = get_parent()
	var from := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen_pos) * REACH)
	query.collide_with_areas = true
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	if get_tree().paused:
		query.collision_mask = PressableSurface.MENU_LAYER
	elif held == null:
		query.collision_mask = PressableSurface.LAYER
		while true:
			query.exclude = exclude
			var surface := space.intersect_ray(query)
			if surface.is_empty():
				break
			if surface.collider.catches(surface.position):
				return surface
			exclude.append(surface.rid)
		query.collision_mask = 0xFFFFFFFF
	if held:
		exclude.append_array(held.exclusions())
	while true:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not (hit.collider is Request or hit.collider is PressableSurface and (held or not hit.collider.catches(hit.position))):
			return hit
		exclude.append(hit.rid)
	return {}
