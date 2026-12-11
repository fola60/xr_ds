extends Node

const POOL := 6
const VARIED := [&"grab", &"drop", &"hover", &"press", &"plug", &"unplug", &"process"]
const VOLUME := {
	&"grab": -6.0, &"drop": -6.0, &"accept": -5.0, &"hover": -9.0, &"press": -3.0, &"fail": -6.0,
	&"menu_open": -11.0, &"menu_close": -11.0, &"plug": -12.0, &"unplug": -12.0, &"complete": -10.0, &"fail_level": -12.0,
	&"beep": -16.0, &"process": -22.0,
}

var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer3D] = []
var _next_flat := 0
var _next_spatial := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for file in DirAccess.get_files_at("res://audio"):
		var path := file.trim_suffix(".import")
		if path.get_extension() in ["ogg", "wav"]:
			_streams[StringName(path.get_basename())] = load("res://audio/" + path)
	for i in POOL:
		var flat := AudioStreamPlayer.new()
		add_child(flat)
		_flat.append(flat)
		var spatial := AudioStreamPlayer3D.new()
		spatial.unit_size = 3.0
		add_child(spatial)
		_spatial.append(spatial)


func play(sound: StringName, at: Variant = null) -> void:
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		return
	var player: Node
	if at is Vector3:
		player = _spatial[_next_spatial]
		_next_spatial = (_next_spatial + 1) % POOL
		player.global_position = at
	else:
		player = _flat[_next_flat]
		_next_flat = (_next_flat + 1) % POOL
	player.stream = stream
	player.volume_db = VOLUME.get(sound, 0.0)
	player.pitch_scale = randf_range(0.94, 1.06) if sound in VARIED else 1.0
	player.play()


func feedback(kind: StringName, at: Vector3) -> void:
	if kind != &"press":
		play(kind, at)
