class_name PartCard
extends Holdable
## Installing swaps parts: the card then holds the part that came out, ready to sell or reuse.

const POP_SPEED := 0.7
const POP_LIFT := 1.3

@export var part: ServerPart


func _ready() -> void:
	_refresh()


func install_into(server: Server) -> void:
	var old := server.install(part)
	if old == null:
		queue_free()
		return
	part = old
	_refresh()
	global_transform = Transform3D(Basis.IDENTITY, server.global_position + Vector3.UP * 0.1)
	var away := released_from - server.global_position
	away.y = 0.0
	if away.length() > 0.01:
		linear_velocity = away.normalized() * POP_SPEED + Vector3.UP * POP_LIFT


func _refresh() -> void:
	$Label3D.text = part.display_name if part else "?"
	# Show the real part: a CPU with its heatsink and core lights, or one RAM stick per GB.
	var model: Node3D = $Model
	for child in model.get_children():
		child.queue_free()
	if part:
		model.add_child(PartVisuals.part_model(part))
