class_name PressableSurface
extends StaticBody3D

signal pressed(at: Vector2)
signal hovered(at: Vector2)

const LAYER := 1 << 19
const MENU_LAYER := 1 << 20

var layer := LAYER
var meters: Vector2
var pixels: Vector2
var solid_at: Callable ## Given a pixel, whether pointing stops there. Unset: everywhere.

var _box := BoxShape3D.new()


func setup(size_m: Vector2, size_px: Vector2) -> void:
	collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = _box
	add_child(shape)
	resize(size_m, size_px)


func resize(size_m: Vector2, size_px: Vector2) -> void:
	meters = size_m
	pixels = size_px
	_box.size = Vector3(meters.x, meters.y, 0.01)


## Whether a pointer hitting this point stops here, rather than passing through.
func catches(point: Vector3) -> bool:
	return not solid_at.is_valid() or solid_at.call(_to_pixels(point))


func set_enabled(on: bool) -> void:
	collision_layer = layer if on else 0


static func mask(tree: SceneTree) -> int:
	return MENU_LAYER if tree.paused else LAYER


func press(point: Vector3) -> void:
	Sfx.play(&"press", point)
	pressed.emit(_to_pixels(point))


func hover(point: Vector3) -> void:
	hovered.emit(_to_pixels(point))


func _to_pixels(point: Vector3) -> Vector2:
	var p := to_local(point)
	return Vector2((p.x / meters.x + 0.5) * pixels.x, (0.5 - p.y / meters.y) * pixels.y)
