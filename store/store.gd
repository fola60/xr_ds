class_name Store
extends Node3D
## The shop: a wall of items to buy, a delivery pad in front of it where everything bought
## appears (devices in the middle, part cards around the edge), and a bin for selling. Each level sets which items are enabled.
## Each item on the wall floats as its real model, slowly turning, with its name and price below.
## For desktop testing, items on the wall can be clicked with the mouse; the XR pointer will call buy().

signal purchased(item: ShopItem, thing: Node3D)

const CARD_SCENE := preload("res://store/part_card.tscn")
const COLUMNS := 4
const BUTTON_SIZE := Vector3(0.78, 0.42, 0.04)
const PREVIEW_SIZE := 0.24 ## Metres; each model is scaled so its longest side is this long.
const PREVIEW_SPIN := 0.6 ## Radians per second.
const LOCKED_FADE := 0.75 ## How see-through a locked item's model is.
const SELL_BACK := 0.5 ## Fraction of the price returned when selling.
const PAD_CLEAR_RADIUS := 0.7 ## Metres; a device closer than this blocks delivery.
const MESSAGE_TIME := 2.0

const AFFORDABLE_COLOR := Color(0.45, 1.0, 0.55) ## Price text when you can buy it.
const UNAFFORDABLE_COLOR := Color(1.0, 0.45, 0.4)
const LOCKED_COLOR := Color(0.6, 0.6, 0.6)

@export var catalog: Array[ShopItem] = [] ## Everything shown on the wall.
@export var enabled: Array[ShopItem] = [] ## What this level lets the player buy; the rest show as locked.
@export var spawn_height := 0.5 ## How far above the pad a delivered device appears.

var _buttons := {} ## ShopItem -> {"label", "spinner", "model", "state"}
var _message := ""
var _message_left := 0.0

@onready var _items: Node3D = $Wall/Items
@onready var _header: Label3D = $Wall/Header
@onready var _slots: Node3D = $Pad/Slots
@onready var _pad: Node3D = $Pad


func _ready() -> void:
	get_viewport().physics_object_picking = true # Lets the mouse click wall items.
	for i in catalog.size():
		var button := _make_button(catalog[i])
		var col := i % COLUMNS
		var row := i / COLUMNS
		button.position = Vector3((col - (COLUMNS - 1) / 2.0) * (BUTTON_SIZE.x + 0.1), -row * (BUTTON_SIZE.y + 0.08), 0)
		_items.add_child(button)


func _process(delta: float) -> void:
	_message_left -= delta
	_header.text = "STORE   Coins: %d" % GameState.coins
	if _message_left > 0.0:
		_header.text += "\n" + _message
	for item: ShopItem in _buttons:
		var b: Dictionary = _buttons[item]
		b.spinner.rotate_y(PREVIEW_SPIN * delta)
		var state := "locked" if item not in enabled else ("ok" if GameState.coins >= item.get_price() else "poor")
		if state != b.state:
			b.state = state
			_show_state(item, b)


## Buys an item if it's enabled, affordable and there's room to deliver it.
func buy(item: ShopItem) -> bool:
	if item not in enabled:
		return _fail("Locked")
	if GameState.coins < item.get_price():
		return _fail("Not enough coins")

	var thing: Node3D
	if item.is_large():
		if not _pad_clear():
			return _fail("Delivery pad blocked")
		thing = item.scene.instantiate()
		get_parent().add_child(thing)
		thing.global_position = _pad.global_position + Vector3.UP * spawn_height
	else:
		var slot := _free_slot()
		if slot == null:
			return _fail("Pad full")
		thing = CARD_SCENE.instantiate()
		thing.part = item.part
		slot.add_child(thing)

	GameState.coins -= item.get_price()
	purchased.emit(item, thing)
	return true


## Sells a device or part card back for part of what it cost. The bin will call this
## when something is dropped in.
func sell(thing: Node3D) -> void:
	var value := 0
	if thing is PartCard:
		value = thing.part.price
	elif thing is Device:
		for item in catalog:
			if item.scene and item.scene.resource_path == thing.scene_file_path:
				value = item.get_price()
		if thing is Server:
			value += thing.cpu.price + thing.ram.price
		for d in get_tree().get_nodes_in_group("devices"):
			d.disconnect_from(thing) # So nothing keeps sending to it.
	GameState.coins += int(value * SELL_BACK)
	thing.queue_free()


func _make_button(item: ShopItem) -> Area3D:
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = BUTTON_SIZE
	area.add_child(shape)

	# The model floats and turns slowly, with its name and price below.
	var spinner := Node3D.new()
	spinner.position = Vector3(0, 0.07, 0)
	area.add_child(spinner)
	var model := _preview_model(item)
	if model:
		_fit(model, PREVIEW_SIZE)
		spinner.add_child(model)

	var label := Label3D.new()
	label.position = Vector3(0, -0.13, 0)
	label.pixel_size = 0.004
	label.font_size = 14
	label.outline_size = 4
	area.add_child(label)

	area.input_event.connect(_on_button_input.bind(item))
	_buttons[item] = {"label": label, "spinner": spinner, "model": model, "state": ""}
	return area


## The item's real model: a part's own model, or a device's preview (a server set up as a base server).
func _preview_model(item: ShopItem) -> Node3D:
	if item.part:
		return PartVisuals.part_model(item.part)
	if item.preview:
		var model: Node3D = item.preview.instantiate()
		if model.find_child("RamStick1", true, false):
			PartVisuals.show_base_server(model)
		return model
	return null


## Scales a model so its longest side is `size`, centred on its parent.
func _fit(model: Node3D, size: float) -> void:
	var box := _bounds(model, Transform3D.IDENTITY)
	if model is VisualInstance3D: # The model's root can itself be the mesh.
		box = model.get_aabb() if box.size == Vector3.ZERO else box.merge(model.get_aabb())
	var longest := box.get_longest_axis_size()
	if longest <= 0.0:
		return
	model.scale = Vector3.ONE * (size / longest)
	model.position = -box.get_center() * model.scale


## Bounding box of every visible mesh under a node, in that node's space.
func _bounds(node: Node, xform: Transform3D) -> AABB:
	var box := AABB()
	var found := false
	for child in node.get_children():
		if child is Node3D and not child.visible:
			continue
		var child_xform: Transform3D = xform * child.transform if child is Node3D else xform
		var parts: Array[AABB] = []
		if child is VisualInstance3D:
			parts.append(child_xform * child.get_aabb())
		var inner := _bounds(child, child_xform)
		if inner.size != Vector3.ZERO:
			parts.append(inner)
		for p in parts:
			box = p if not found else box.merge(p)
			found = true
	return box


## Locked: faded model and grey "LOCKED". Otherwise the price, green if affordable, red if not.
func _show_state(item: ShopItem, b: Dictionary) -> void:
	match b.state:
		"locked":
			b.label.text = "%s\nLOCKED" % item.label()
			b.label.modulate = LOCKED_COLOR
		"poor":
			b.label.text = "%s\n%d coins" % [item.label(), item.get_price()]
			b.label.modulate = UNAFFORDABLE_COLOR
		_:
			b.label.text = "%s\n%d coins" % [item.label(), item.get_price()]
			b.label.modulate = AFFORDABLE_COLOR
	if b.model:
		_set_fade(b.model, LOCKED_FADE if b.state == "locked" else 0.0)


func _set_fade(node: Node, amount: float) -> void:
	if node is GeometryInstance3D:
		node.transparency = amount
	for child in node.get_children():
		_set_fade(child, amount)


func _on_button_input(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape: int, item: ShopItem) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		buy(item)


func _pad_clear() -> bool:
	for d: Node3D in get_tree().get_nodes_in_group("devices"):
		var offset := d.global_position - _pad.global_position
		offset.y = 0.0
		if offset.length() < PAD_CLEAR_RADIUS:
			return false
	return true


func _free_slot() -> Node3D:
	for slot: Node3D in _slots.get_children():
		if slot.get_child_count() == 0:
			return slot
	return null


func _fail(message: String) -> bool:
	_message = message
	_message_left = MESSAGE_TIME
	return false
