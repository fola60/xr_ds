class_name RoomPlanner
extends Node
## scans scene anchors and places walls tables and floor items without overlap

const GAP := 0.25
const FURNITURE_DEPTH := 0.8
const FRAME_DEPTH := 0.15
const BEHIND_WALL := 0.3
const CLEARANCE := 0.15
const MAX_DISTANCE := 4.0
const SEARCH_STEP := 0.2
const SEARCH_RINGS := 10
const RESCAN := 1.0
const TABLE_INSET := 0.15

var _walls: Array[Dictionary] = []
var _tables: Array[Dictionary] = []
var _furniture: Array[PackedVector3Array] = []
var _planned := false
var _anchor_count := 0
var _rescan_in := 0.0

@onready var _area: PlayArea = get_parent()


func _enter_tree() -> void:
	add_to_group(&"room_planner")


func _process(delta: float) -> void:
	_rescan_in -= delta
	if not _planned or _rescan_in > 0.0:
		return
	_rescan_in = RESCAN
	if _tracked_anchors() != _anchor_count:
		plan()


func plan() -> void:
	_planned = true
	_anchor_count = _tracked_anchors()
	if _anchor_count > XRMode.room_anchors:
		for key in XRMode.room_fixtures.keys():
			if not XRMode.manual_fixtures.get(key, false):
				XRMode.room_fixtures.erase(key)
		XRMode.room_anchors = _anchor_count
	scan()
	var items: Array[Placeable] = []
	for item: Placeable in get_tree().get_nodes_in_group(&"placeables"):
		var fixture := item.body is UserDoor or item.body is Store
		if fixture and XRMode.room_fixtures.has(item.body.name):
			item.body.global_transform = XRMode.room_fixtures[item.body.name]
			item.pinned = true
			item.placed = true
		else:
			item.placed = item.pinned
			if not item.pinned:
				item.go_home()
		items.append(item)
	items.sort_custom(func(a: Placeable, b: Placeable) -> bool:
		return a.on_wall and not b.on_wall or a.on_wall == b.on_wall and a.half_width > b.half_width)
	for item in items:
		if not item.placed:
			settle(item, item.body.global_position, true)
		if item.body is UserDoor or item.body is Store:
			XRMode.room_fixtures[item.body.name] = item.body.global_transform


## collects tracked wall table frame and furniture anchors and marks blocked wall spans
func scan() -> void:
	_walls.clear()
	_tables.clear()
	_furniture.clear()
	var frames: Array[PackedVector3Array] = []
	var viewer := _viewer()
	for anchor: SceneAnchor in get_tree().get_nodes_in_group(&"scene_anchors"):
		if not anchor.is_tracked():
			continue
		if anchor.is_a("table") and anchor.rect.has_area():
			var top := 0.0
			for c in anchor.rect_corners():
				top += c.y / 4.0
			_tables.append({"xform": anchor.global_transform, "rect": anchor.rect, "top": top})
		if anchor.is_a("wall_face"):
			var wall := _wall(anchor, viewer)
			if not wall.is_empty():
				_walls.append(wall)
		elif anchor.is_a("door_frame") or anchor.is_a("window_frame"):
			frames.append(anchor.corners())
		elif anchor.box.has_volume() and not anchor.is_a("global_mesh"):
			_furniture.append(anchor.corners())
	for wall in _walls:
		for corners in frames:
			_block(wall, corners, FRAME_DEPTH)
		for corners in _furniture:
			_block(wall, corners, FURNITURE_DEPTH)


## places an item on the nearest free wall table or floor spot
func settle(item: Placeable, near: Vector3, any_table := false) -> void:
	var spot: Variant
	if item.on_wall:
		spot = wall_spot(item, near)
	else:
		spot = table_spot(item, near, any_table)
		if spot == null:
			spot = floor_spot(item, near)
	if spot != null:
		item.body.global_transform = spot
	item.placed = true


func wall_spot(item: Placeable, near: Vector3) -> Variant:
	var viewer := _viewer()
	var best: Variant = null
	var best_cost := INF
	for wall in _walls:
		var s: float = (near - wall.origin).dot(wall.along)
		for span in _free(wall, item):
			if span.y - span.x < item.half_width * 2.0:
				continue
			var t := clampf(s, span.x + item.half_width, span.y - item.half_width)
			var point: Vector3 = wall.origin + wall.along * t + wall.normal * 0.02
			point.y = item.height()
			if _flat(point - viewer).length() > MAX_DISTANCE:
				continue
			var cost := _flat(point - near).length()
			if cost < best_cost:
				best_cost = cost
				best = Transform3D(Basis(wall.along, Vector3.UP, wall.normal), point)
	return best


func table_spot(item: Placeable, near: Vector3, any_table: bool) -> Variant:
	var viewer := _viewer()
	var best: Variant = null
	var best_cost := INF
	for table in _tables:
		var xform: Transform3D = table.xform
		var rect: Rect2 = table.rect
		var local := xform.affine_inverse() * Vector3(near.x, table.top, near.z)
		if not any_table and not rect.has_point(Vector2(local.x, local.y)):
			continue
		var inner := rect.grow(-TABLE_INSET)
		var spot := rect.get_center()
		if not any_table:
			spot = Vector2(local.x, local.y).clamp(inner.position, inner.end) if inner.has_area() else spot
		var point := xform * Vector3(spot.x, spot.y, 0.0)
		point.y = table.top + item.home.origin.y
		if _flat(point - viewer).length() > MAX_DISTANCE or _crowded(item, point):
			continue
		var cost := _flat(point - near).length()
		if cost < best_cost:
			best_cost = cost
			var facing := _flat(viewer - point)
			best = Transform3D(Basis.looking_at(-facing) if facing.length() > 0.01 else item.body.global_basis, point)
	return best


## searches outward in concentric rings for an unobstructed floor point
func floor_spot(item: Placeable, near: Vector3) -> Transform3D:
	var spot := item.body.global_transform
	for ring in SEARCH_RINGS + 1:
		var count := maxi(1, ring * 8)
		for k in count:
			var angle := TAU * k / count
			var point := near + Vector3(cos(angle), 0.0, sin(angle)) * ring * SEARCH_STEP
			point.y = item.height()
			if _floor_free(item, point):
				spot.origin = point
				return spot
	spot.origin = Vector3(near.x, item.height(), near.z)
	return spot


## intersects a ray against the floor tables and walls
func ray_point(from: Vector3, dir: Vector3) -> Variant:
	var best_t := INF
	if dir.y < -0.01:
		best_t = -from.y / dir.y
		for table in _tables:
			var t: float = (table.top - from.y) / dir.y
			var local: Vector3 = (table.xform as Transform3D).affine_inverse() * (from + dir * t)
			if t > 0.0 and t < best_t and (table.rect as Rect2).has_point(Vector2(local.x, local.y)):
				best_t = t
	for wall in _walls:
		var facing: float = dir.dot(wall.normal)
		if absf(facing) < 0.01:
			continue
		var t: float = (wall.origin - from).dot(wall.normal) / facing
		if t <= 0.0 or t >= best_t:
			continue
		var s: float = (from + dir * t - wall.origin).dot(wall.along)
		if s >= wall.lo and s <= wall.hi:
			best_t = t
	if best_t == INF or best_t > MAX_DISTANCE * 2.0:
		return null
	var point := from + dir * best_t
	point.y = 0.0
	return point


func has_walls() -> bool:
	return not _walls.is_empty()


func _free(wall: Dictionary, item: Placeable) -> Array[Vector2]:
	var spans: Array[Vector2] = [Vector2(wall.lo, wall.hi)]
	for cut: Vector2 in wall.blocked:
		spans = _subtract(spans, cut)
	for other: Placeable in get_tree().get_nodes_in_group(&"placeables"):
		if other == item or not other.placed:
			continue
		var offset: Vector3 = other.body.global_position - wall.origin
		var s: float = offset.dot(wall.along)
		var reach := other.half_width + GAP
		if other.on_wall:
			if absf(offset.dot(wall.normal)) < 0.2 and other.body.global_basis.z.dot(wall.normal) > 0.9:
				spans = _subtract(spans, Vector2(s - reach, s + reach))
		elif offset.dot(wall.normal) < other.half_width + item.depth + CLEARANCE:
			spans = _subtract(spans, Vector2(s - reach, s + reach))
	return spans


func _floor_free(item: Placeable, point: Vector3) -> bool:
	var radius := item.half_width + CLEARANCE
	for corners in _furniture:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for c in corners:
			lo = lo.min(Vector2(c.x, c.z))
			hi = hi.max(Vector2(c.x, c.z))
		if point.x > lo.x - radius and point.x < hi.x + radius and point.z > lo.y - radius and point.z < hi.y + radius:
			return false
	for wall in _walls:
		var offset: Vector3 = point - wall.origin
		var s: float = offset.dot(wall.along)
		if s > wall.lo - radius and s < wall.hi + radius and offset.dot(wall.normal) < radius:
			return false
	for other: Placeable in get_tree().get_nodes_in_group(&"placeables"):
		if other == item or not other.placed:
			continue
		var local := other.body.global_transform.affine_inverse() * point
		if other.on_wall:
			if absf(local.x) < other.half_width + radius and local.z < other.depth + radius:
				return false
		elif _flat(local).length() < other.half_width + radius:
			return false
	return true


func _crowded(item: Placeable, point: Vector3) -> bool:
	for other: Placeable in get_tree().get_nodes_in_group(&"placeables"):
		if other != item and other.placed and _flat(other.body.global_position - point).length() < other.half_width + item.half_width:
			return true
	return false


func _wall(anchor: SceneAnchor, viewer: Vector3) -> Dictionary:
	var xform := anchor.global_transform
	var normal := _flat(xform.basis.z)
	if normal.length() < 0.5:
		return {}
	normal = normal.normalized()
	if normal.dot(viewer - xform.origin) < 0.0:
		normal = -normal
	var along := Vector3.UP.cross(normal)
	var lo := INF
	var hi := -INF
	for c in anchor.corners():
		var s := (c - xform.origin).dot(along)
		lo = minf(lo, s)
		hi = maxf(hi, s)
	return {"origin": xform.origin, "along": along, "normal": normal, "lo": lo, "hi": hi, "blocked": []}


func _block(wall: Dictionary, corners: PackedVector3Array, depth: float) -> void:
	var lo := INF
	var hi := -INF
	var near := INF
	var far := -INF
	for c in corners:
		var offset: Vector3 = c - wall.origin
		var s: float = offset.dot(wall.along)
		var d: float = offset.dot(wall.normal)
		lo = minf(lo, s)
		hi = maxf(hi, s)
		near = minf(near, d)
		far = maxf(far, d)
	if near < depth and far > -BEHIND_WALL:
		wall.blocked.append(Vector2(lo - GAP, hi + GAP))


func _tracked_anchors() -> int:
	var count := 0
	for anchor: SceneAnchor in get_tree().get_nodes_in_group(&"scene_anchors"):
		if anchor.is_tracked():
			count += 1
	return count


func _viewer() -> Vector3:
	return _area.player.get_head().global_position


static func _subtract(spans: Array[Vector2], cut: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for span in spans:
		if cut.y <= span.x or cut.x >= span.y:
			out.append(span)
			continue
		if cut.x > span.x:
			out.append(Vector2(span.x, cut.x))
		if cut.y < span.y:
			out.append(Vector2(cut.y, span.y))
	return out


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
