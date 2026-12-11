class_name Store
extends Node3D

signal purchased(item: ShopItem, thing: Node3D)
signal sold(thing: Node3D)

const CARD_SCENE := preload("res://store/part_card.tscn")
const PixelLabel := preload("res://ui/pixel_label_3d.gd")
const COLUMNS := 4
const BUTTON_SIZE := Vector3(0.14, 0.12, 0.04)
const BUTTON_GAP := 0.02
const ROW_GAP := 0.045
const PREVIEW_SIZE := 0.08 ## Metres; each model is scaled so its longest side is this long.
const PREVIEW_SPIN := 0.6 ## Radians per second.
const SELL_BACK := 0.5 ## Fraction of the price returned when selling.
const MESSAGE_TIME := 2.0

const AFFORDABLE_COLOR := Color(0.45, 1.0, 0.55) ## Price text when you can buy it.
const UNAFFORDABLE_COLOR := Color(1.0, 0.45, 0.4)

@export var catalog: Array[ShopItem] = [] ## Everything shown on the wall.
@export var drop_spot := Vector3(0, 0.5, 0.4) ## Where a bought device appears, relative to the store.

var _buttons := {} ## ShopItem -> {"label", "spinner", "state", "upkeep"}
var _message := ""
var _message_left := 0.0

@onready var _items: Node3D = $Wall/Items
@onready var _header: PixelLabel = $Wall/Header


func _ready() -> void:
	for i in catalog.size():
		var button := _make_button(catalog[i])
		var col := i % COLUMNS
		var row := i / COLUMNS
		button.position = Vector3((col - (COLUMNS - 1) / 2.0) * (BUTTON_SIZE.x + BUTTON_GAP), -row * (BUTTON_SIZE.y + ROW_GAP), 0)
		_items.add_child(button)
	var store_help := HelpButton.new("Store", "Grab any item to buy it. More cores let a server handle more requests at once; more RAM lets it hold more data. Running devices costs upkeep over time.", false, Vector3(0.0, 0.16, 0.02))
	store_help.position = Vector3(0.19, 0.2, 0.025)
	$Wall.add_child(store_help)
	var bin_help := HelpButton.new("Sell Bin", "Drop any device or part card in the bin to sell it back for half its price and stop its upkeep. Broken servers cannot be refunded.", true, Vector3(0.0, 0.16, 0.02))
	bin_help.position = Vector3(0.16, 0.33, 0.0)
	$Bin.add_child(bin_help)


func _process(delta: float) -> void:
	_message_left -= delta
	var title := "STORE\n" + _message if _message_left > 0.0 else "STORE"
	if _header.text != title:
		_header.text = title
	for item: ShopItem in _buttons:
		var b: Dictionary = _buttons[item]
		b.spinner.rotate_y(PREVIEW_SPIN * delta)
		var state := "ok" if GameState.coins >= item.get_price() else "poor"
		if state != b.state:
			b.state = state
			_show_state(item, b)


func buy(item: ShopItem, at := Vector3.ZERO) -> Node3D:
	if GameState.coins < item.get_price():
		return _fail("Not enough coins")

	var thing: Node3D
	if item.is_large():
		thing = item.scene.instantiate()
		get_parent().add_child(thing)
		thing.global_position = global_transform * drop_spot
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
		if thing.purchased:
			for item in catalog:
				if item.scene and item.scene.resource_path == thing.scene_file_path:
					value = item.get_price()
			if thing is Server:
				if thing.broken:
					value = 0
				else:
					value += thing.parts_price()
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

	var label := PixelLabel.new()
	label.position = Vector3(0, -0.034, 0)
	label.cell_size = 0.0023
	label.top_aligned = true
	area.add_child(label)

	_buttons[item] = {"label": label, "spinner": spinner, "state": "", "upkeep": item.get_upkeep()}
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


func _show_state(item: ShopItem, b: Dictionary) -> void:
	b.label.text = "%s\n%d coins" % [item.label(), item.get_price()]
	b.label.color = AFFORDABLE_COLOR if b.state == "ok" else UNAFFORDABLE_COLOR


func _fail(message: String) -> Node3D:
	_message = message
	_message_left = MESSAGE_TIME
	return null
