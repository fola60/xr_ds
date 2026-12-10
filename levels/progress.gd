class_name Progress
extends RefCounted

const FILE := "user://progress.cfg"
const LEVELS := [
	{"path": "res://levels/level_1.tscn", "title": "Scale up"},
	{"path": "res://levels/level_2.tscn", "title": "Balancing"},
	{"path": "res://levels/level_3.tscn", "title": "Shared DB"},
	{"path": "res://levels/level_4.tscn", "title": "Cost"},
	{"path": "res://levels/level_5.tscn", "title": "Caching"},
	{"path": "res://levels/level_6.tscn", "title": "Replicas"},
	{"path": "res://levels/level_7.tscn", "title": "Retries"},
	{"path": "res://levels/level_8.tscn", "title": "Limits"},
]


static func index_of(path: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i].path == path:
			return i
	return -1


static func unlocked() -> int:
	return clampi(int(_load().get_value("progress", "unlocked", 0)), 0, LEVELS.size() - 1)


static func done(index: int) -> bool:
	return index in _load().get_value("progress", "done", [])


static func finish(index: int) -> void:
	if index < 0:
		return
	var cfg := _load()
	var finished: Array = cfg.get_value("progress", "done", [])
	if index not in finished:
		finished.append(index)
	cfg.set_value("progress", "done", finished)
	cfg.set_value("progress", "unlocked", maxi(unlocked(), mini(index + 1, LEVELS.size() - 1)))
	cfg.save(FILE)


static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	return cfg
