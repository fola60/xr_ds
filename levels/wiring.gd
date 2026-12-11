class_name Wiring
extends Node3D
## manages directed plugs sockets and cables between the user door and devices

const LINKED := Color(0.62, 0.64, 0.68)
const VALID := Color(0.4, 1.0, 0.5)
const LOOSE := Color(0.42, 0.44, 0.47)
const INTERNET := Color(0.95, 0.55, 0.2) ## Cables coming in from the internet.
const DOOR_ANCHOR := Vector3(0, 0.03, 0.3)
const LB_CABLES := 6
const PLUG_GAP := 0.07
const SPREAD := 0.1
const REACH := 0.3
const RETURN_SPEED := 12.0

var _sources: Array[Node3D] = []
var _sockets: Array[Socket] = []
var _cables: Array[Cable] = []
var _boxes := {}


func _enter_tree() -> void:
	add_to_group(&"wiring")


## A plug's cable colour: orange from the internet, grey elsewhere, darker while unplugged.
static func color_of(plug: Plug) -> Color:
	if plug.source is UserDoor:
		return INTERNET if plug.target else INTERNET.darkened(0.35)
	return LINKED if plug.target else LOOSE


func cable_between(from: Node3D, to: Node3D) -> Cable:
	for c in _cables:
		if c.source == from and is_instance_valid(c.plug) and c.plug.target == to:
			return c
	return null


func attach(node: Node3D) -> void:
	if node is Server or node is LoadBalancer or node is Database or node is Cache or node is MessageQueue:
		var socket := Socket.new()
		socket.wiring = self
		node.add_child(socket)
		socket.fit(box(node))
		_sockets.append(socket)
	if node is UserDoor or node is LoadBalancer or node is Server or node is Cache or node is MessageQueue:
		_sources.append(node)


## checks allowed directed connections between device types
static func can_link(from: Node3D, to: Node3D) -> bool:
	if from is UserDoor:
		return to is Server or to is LoadBalancer or to is MessageQueue
	if from is LoadBalancer:
		return to is Server or to is MessageQueue
	if from is MessageQueue:
		return to is Server or to is LoadBalancer
	if from is Server:
		return to is Database or to is Cache
	if from is Cache:
		return to is Database
	return false


static func fans_out(from: Node3D) -> bool:
	return from is LoadBalancer or from is MessageQueue


func can_plug(plug: Plug, to: Device) -> bool:
	var from := plug.source
	if not is_instance_valid(from) or from == to or not can_link(from, to):
		return false
	if fans_out(from) and to in from.downstream:
		return false
	return not _reaches(to, from)


func _reaches(start: Device, target: Node3D) -> bool:
	var seen: Array[Node3D] = []
	var frontier: Array[Node3D] = [start]
	while not frontier.is_empty():
		var node: Node3D = frontier.pop_front()
		if node == target:
			return true
		if node in seen:
			continue
		seen.append(node)
		if node is Device:
			for d in node.downstream:
				if is_instance_valid(d):
					frontier.append(d)
	return false


func socket_near(plug: Plug, point: Vector3) -> Socket:
	var best: Socket = null
	var best_distance := REACH
	for s in _sockets:
		if not is_instance_valid(s) or not can_plug(plug, s.device):
			continue
		var d := s.distance_to(point)
		if d < best_distance:
			best = s
			best_distance = d
	return best


func plug_in(plug: Plug, to: Device) -> void:
	var from := plug.source
	if from is UserDoor:
		from.source = to
	else:
		if not fans_out(from):
			for d in from.downstream.duplicate():
				if can_link(from, d):
					from.disconnect_from(d)
		from.connect_to(to)
	plug.target = to
	_park(plug, _plugged_into(to).size())
	Sfx.play(&"plug", plug.global_position)


func unplug(plug: Plug) -> void:
	var from := plug.source
	var to := plug.target
	plug.target = null
	if to:
		Sfx.play(&"unplug", plug.global_position)
	if from is UserDoor:
		if from.source == to:
			from.source = null
	elif is_instance_valid(to):
		from.disconnect_from(to)


func links(from: Node3D) -> Array[Device]:
	var found: Array[Device] = []
	if from is UserDoor:
		var to: Node = from.source
		if to is Device and is_instance_valid(to) and not to.is_queued_for_deletion():
			found.append(to)
		return found
	for d in from.downstream:
		if is_instance_valid(d) and not d.is_queued_for_deletion() and can_link(from, d):
			found.append(d)
	return found


func plugs(from: Node3D) -> Array[Plug]:
	var found: Array[Plug] = []
	for c in _cables:
		if c.source == from:
			found.append(c.plug)
	return found


func anchor(cable: Cable) -> Vector3:
	var from := cable.source
	if from is UserDoor:
		return from.global_transform * DOOR_ANCHOR
	var mine := plugs(from)
	var shift := (mine.find(cable.plug) - (mine.size() - 1) / 2.0) * SPREAD
	var b := box(from)
	return from.global_transform * Vector3(b.get_center().x + shift, b.position.y + minf(0.06, b.size.y * 0.3), b.position.z)


func box(device: Node3D) -> AABB:
	if device not in _boxes:
		_boxes[device] = _measure(device)
	return _boxes[device]


func _physics_process(delta: float) -> void:
	for i in range(_sources.size() - 1, -1, -1):
		if not is_instance_valid(_sources[i]) or _sources[i].is_queued_for_deletion():
			_sources.remove_at(i)
	for i in range(_sockets.size() - 1, -1, -1):
		if not is_instance_valid(_sockets[i]) or _sockets[i].is_queued_for_deletion():
			_sockets.remove_at(i)
	for c in _cables.duplicate():
		if not c.source in _sources:
			_remove(c)
	for from in _sources:
		_sync(from)
	var into := {}
	var held: Array[Plug] = []
	for c in _cables:
		var plug := c.plug
		plug.set_color(color_of(plug))
		if plug.target:
			var list: Array = into.get(plug.target, [])
			list.append(plug)
			into[plug.target] = list
		elif plug.holder:
			held.append(plug)
		else:
			plug.global_transform = plug.global_transform.interpolate_with(_rest_spot(c), minf(1.0, delta * RETURN_SPEED))
	for to: Device in into:
		for i in into[to].size():
			_park(into[to][i], i, into[to].size())
	for s in _sockets:
		s.hint(held.any(func(p: Plug) -> bool: return can_plug(p, s.device)))


## syncs live cables with downstream links and keeps one loose plug ready
func _sync(from: Node3D) -> void:
	var wanted := links(from)
	var mine := _cables.filter(func(c: Cable) -> bool: return c.source == from)
	for c: Cable in mine:
		if c.plug.target and not c.plug.target in wanted:
			_loosen(c.plug)
	var taken := mine.filter(func(c: Cable) -> bool: return c.plug.target != null).map(func(c: Cable) -> Device: return c.plug.target)
	for to in wanted:
		if to in taken:
			continue
		var cable: Cable = null
		for c: Cable in mine:
			if c.plug.target == null and c.plug.holder == null:
				cable = c
				break
		if cable == null:
			cable = _add(from)
			mine.append(cable)
		cable.plug.target = to
		cable.plug.freeze = true
	var spare := 0
	if fans_out(from):
		spare = 1 if wanted.size() < LB_CABLES else 0
	elif wanted.is_empty():
		spare = 1
	var loose := mine.filter(func(c: Cable) -> bool: return c.plug.target == null)
	while loose.size() < spare:
		loose.append(_add(from))
	for c: Cable in loose:
		if loose.size() <= spare:
			break
		if c.plug.holder == null:
			loose.erase(c)
			_remove(c)


func _add(from: Node3D) -> Cable:
	var plug := Plug.new()
	plug.wiring = self
	plug.source = from
	add_child(plug)
	var cable := Cable.new()
	cable.wiring = self
	cable.source = from
	cable.plug = plug
	add_child(cable)
	_cables.append(cable)
	_rest(cable)
	return cable


func _remove(cable: Cable) -> void:
	_cables.erase(cable)
	if is_instance_valid(cable.plug):
		if cable.plug.holder:
			cable.plug.holder.lose_item()
		cable.plug.queue_free()
	cable.queue_free()


func _rest(cable: Cable) -> void:
	cable.plug.global_transform = _rest_spot(cable)
	cable.plug.freeze = true


func _rest_spot(cable: Cable) -> Transform3D:
	var from := cable.source
	var loose := plugs(from).filter(func(p: Plug) -> bool: return p.target == null)
	var count := loose.size()
	var b := box(from)
	var spacing := minf(Plug.SIZE.x + 0.02, b.size.x * 0.9 / maxi(count - 1, 1))
	var spot := Vector3(b.get_center().x + (loose.find(cable.plug) - (count - 1) / 2.0) * spacing, b.end.y + Plug.SIZE.y / 2.0, b.get_center().z)
	var basis := from.global_basis.orthonormalized() * Basis(Vector3.UP, PI)
	return Transform3D(basis, from.global_transform * spot)


func _loosen(plug: Plug) -> void:
	plug.target = null
	plug.freeze = true


func _park(plug: Plug, index: int, count := 1) -> void:
	var to := plug.target
	var b := box(to)
	var spacing := minf(0.11, b.size.x * 0.9 / maxi(count - 1, 1))
	var spot := Vector3(b.get_center().x + (index - (count - 1) / 2.0) * spacing, b.position.y + minf(0.08, b.size.y * 0.3), b.position.z - PLUG_GAP)
	var basis := to.global_basis.orthonormalized() * Basis(Vector3.UP, PI)
	plug.freeze = true
	plug.global_transform = Transform3D(basis, to.global_transform * spot)


func _plugged_into(to: Device) -> Array[Plug]:
	var found: Array[Plug] = []
	for c in _cables:
		if c.plug.target == to:
			found.append(c.plug)
	return found


## computes the model bounding box excluding ui quads sockets and top level nodes
func _measure(device: Node3D) -> AABB:
	var inverse := device.global_transform.affine_inverse()
	var found := false
	var result := AABB(Vector3(-0.15, -0.15, -0.15), Vector3(0.3, 0.3, 0.3))
	for node in device.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh is CanvasQuad or not mesh.is_visible_in_tree() or _decoration(mesh, device):
			continue
		var part := inverse * mesh.global_transform * mesh.get_aabb()
		result = part if not found else result.merge(part)
		found = true
	return result


func _decoration(node: Node, device: Node) -> bool:
	var n := node
	while n and n != device:
		if n is PressableSurface or n is Holdable or n is Socket or n is Node3D and (n as Node3D).top_level:
			return true
		n = n.get_parent()
	return false
