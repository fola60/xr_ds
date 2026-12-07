class_name WallMount
extends Node

@export var play_area: PlayArea
@export var max_distance := 3.0
@export var half_size := Vector2(0.5, 0.5)
@export var gap := 0.02
@export var on_floor := false

var is_mounted := false

var _placed := false
var _home: Transform3D

@onready var _parent: Node3D = get_parent()


func _ready() -> void:
	_home = _parent.transform
	if XRMode.is_xr:
		play_area.placed.connect(_on_placed)
	else:
		set_process(false)


func _process(_delta: float) -> void:
	if _placed and not is_mounted:
		_mount()


func _on_placed() -> void:
	_placed = true
	is_mounted = false
	if not _parent.top_level:
		_parent.transform = _home


func _mount() -> void:
	var spot := _parent.global_position
	var viewer := play_area.player.get_head().global_position
	var best_dist := max_distance
	for wall: SceneAnchor in get_tree().get_nodes_in_group(&"walls"):
		var anchor := wall.get_parent() as XRNode3D
		if anchor and not anchor.get_has_tracking_data():
			continue
		var xform := wall.global_transform
		var normal := Vector3(xform.basis.z.x, 0.0, xform.basis.z.z)
		if normal.length() < 0.5:
			continue
		normal = normal.normalized()
		if normal.dot(viewer - xform.origin) < 0.0:
			normal = -normal
		var along := Vector3.UP.cross(normal)
		var lo := INF
		var hi := -INF
		var bottom := INF
		var top := -INF
		var r := wall.rect
		for c: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
			var p := xform * Vector3(c.x, c.y, 0.0)
			var s := (p - xform.origin).dot(along)
			lo = minf(lo, s)
			hi = maxf(hi, s)
			bottom = minf(bottom, p.y)
			top = maxf(top, p.y)
		var point := xform.origin + along * _fit((spot - xform.origin).dot(along), lo, hi, half_size.x)
		point.y = spot.y if on_floor else _fit(spot.y, bottom, top, half_size.y)
		var dist := Vector2(spot.x - point.x, spot.z - point.z).length()
		if dist < best_dist:
			best_dist = dist
			_parent.global_transform = Transform3D(Basis(along, Vector3.UP, normal), point + normal * gap)
			is_mounted = true


func _fit(value: float, lo: float, hi: float, half: float) -> float:
	return clampf(value, lo + half, hi - half) if hi - lo > 2.0 * half else (lo + hi) / 2.0
