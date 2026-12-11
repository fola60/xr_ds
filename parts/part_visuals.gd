class_name PartVisuals
## Shared visuals, so a part looks the same on its card as it does inside a server.
## The models come from art_source/build_models.py.

const CPU_MODEL := preload("res://parts/models/cpu.glb")
const RAM_MODEL := preload("res://parts/models/ram_stick.glb")
const BASE_CPU := preload("res://parts/cpu_1core_1ghz.tres")
const BASE_RAM := preload("res://parts/ram_1gb.tres")

const GREEN := Color(0.2, 1.0, 0.35)
const AMBER := Color(1.0, 0.7, 0.1)
const RED := Color(1.0, 0.15, 0.1)
const OFF := Color(0.08, 0.08, 0.08)

static var _leds := {} ## Color -> material, shared by every light of that colour.


## A glowing material for status lights 
static func led(color: Color) -> StandardMaterial3D:
	if color not in _leds:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		if color != OFF:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = 1.5
		_leds[color] = mat
	return _leds[color]


## Shows the heatsink for the CPU's clock speed and one core light per core.
static func show_cpu(model: Node, cpu: CPUPart) -> void:
	model.find_child("Heatsink1GHz", true, false).visible = cpu.clock_ghz < 2.0
	model.find_child("Heatsink2GHz", true, false).visible = cpu.clock_ghz >= 2.0
	for i in 2:
		model.find_child("CoreLight%d" % (i + 1), true, false).visible = i < cpu.cores


## Shows the stick in each RAM slot of a server model, coloured by size.
static func show_ram(model: Node, slots: Array) -> void:
	for i in 4:
		var stick: Node3D = model.find_child("RamStick%d" % (i + 1), true, false)
		var part: RAMPart = slots[i] if i < slots.size() else null
		stick.visible = part != null
		if part:
			tint_ram(stick, part)


## Colours a stick's heat spreader by its size, so 1, 2 and 4 GB sticks tell apart.
static func tint_ram(stick: Node, part: RAMPart) -> void:
	for mesh in stick.find_children("*Spreader*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = _ram_material(part.gb)


static func ram_color(gb: int) -> Color:
	return GREEN if gb <= 1 else (Color(0.3, 0.75, 1.0) if gb == 2 else Color(0.75, 0.45, 1.0))


static func _ram_material(gb: int) -> StandardMaterial3D:
	var key := Color(ram_color(gb), 0.99)
	if key not in _leds:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = ram_color(gb).darkened(0.25)
		mat.metallic = 0.6
		mat.roughness = 0.4
		_leds[key] = mat
	return _leds[key]


## Sets a server model up as a base server for previews
static func show_base_server(model: Node) -> void:
	show_cpu(model, BASE_CPU)
	show_ram(model, [BASE_RAM])


## Builds the model for a part: a CPU with its heatsink and lit core lights,
## or a RAM stick coloured by its size.
static func part_model(part: ServerPart) -> Node3D:
	var holder := Node3D.new()
	if part is CPUPart:
		var model := CPU_MODEL.instantiate()
		holder.add_child(model)
		show_cpu(model, part)
		for i in 2:
			(model.find_child("CoreLight%d" % (i + 1), true, false) as MeshInstance3D).material_override = led(GREEN)
	elif part is RAMPart:
		var stick := RAM_MODEL.instantiate()
		holder.add_child(stick)
		tint_ram(stick, part)
	return holder
