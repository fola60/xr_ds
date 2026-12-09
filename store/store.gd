class_name Store
extends Node3D

signal purchased(item: ShopItem, thing: Node3D)
signal sold(thing: Node3D)

const CARD_SCENE := preload("res://store/part_card.tscn")
const COLUMNS := 4
const BUTTON_SIZE := Vector3(0.14, 0.12, 0.04)
const BUTTON_GAP := 0.02
const PREVIEW_SIZE := 0.08 ## Metres; each model is scaled so its longest side is this long.
const PREVIEW_SPIN := 0.6 ## Radians per second.
const LOCKED_FADE := 0.75 ## How see-through a locked item's model is.
const SELL_BACK := 0.5 ## Fraction of the price returned when selling.
const PAD_CLEAR_RADIUS := 0.17 ## Metres; a device closer than this blocks delivery.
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
@onready var _pad: Node3D = $Pad


func _ready() -> void:
	for i in catalog.size():
		var button := _make_button(catalog[i])
		var col := i % COLUMNS
		var row := i / COLUMNS
		button.position = Vector3((col - (COLUMNS - 1) / 2.0) * (BUTTON_SIZE.x + BUTTON_GAP), -row * (BUTTON_SIZE.y + BUTTON_GAP), 0)
		_items.add_child(button)


func _process(delta: float) -> void:
	_message_left -= delta
	_header.text = "STORE"
	if _message_left > 0.0:
		_header.text += "\n" + _message
	for item: ShopItem in _buttons:
		var b: Dictionary = _buttons[item]
		b.spinner.rotate_y(PREVIEW_SPIN * delta)
		var state := "locked" if item not in enabled else ("ok" if GameState.coins >= item.get_price() else "poor")
		if state != b.state:
			b.state = state
			_show_state(item, b)


func buy(item: ShopItem, at := Vector3.ZERO) -> Node3D:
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
		thing = CARD_SCENE.instantiate()
		thing.part = item.part
		get_parent().add_child(thing)
		thing.global_position = at

	GameState.coins -= item.get_price()
	purchased.emit(item, thing)
	return thing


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
	sold.emit(thing)
	thing.queue_free()


func _make_button(item: ShopItem) -> ShopButton:
	var area := ShopButton.new()
	area.store = self
	area.item = item
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = BUTTON_SIZE
	area.add_child(shape)

	# The model floats and turns slowly, with its name and price below.
	var spinner := Node3D.new()
	spinner.position = Vector3(0, 0.017, 0)
	area.add_child(spinner)
	var model := _preview_model(item)
	if model:
		_fit(model, PREVIEW_SIZE)
		spinner.add_child(model)

	var label := Label3D.new()
	label.position = Vector3(0, -0.043, 0)
	label.pixel_size = 0.0009
	label.font_size = 20
	label.outline_size = 4
	area.add_child(label)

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


func _pad_clear() -> bool:
	for d: Node3D in get_tree().get_nodes_in_group("devices"):
		var offset := d.global_position - _pad.global_position
		offset.y = 0.0
		if offset.length() < PAD_CLEAR_RADIUS:
			return false
	return true


func _fail(message: String) -> Node3D:
	_message = message
	_message_left = MESSAGE_TIME
	return null
