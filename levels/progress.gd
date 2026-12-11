class_name Progress
extends RefCounted

const FILE := "user://progress.cfg"
const LEVELS := [
	{"path": "res://levels/level_1.tscn", "title": "Scale up"},
	{"path": "res://levels/level_2.tscn", "title": "Balancing"},
	{"path": "res://levels/level_3.tscn", "title": "Spikes"},
	{"path": "res://levels/level_4.tscn", "title": "Caching"},
	{"path": "res://levels/level_5.tscn", "title": "Replicas"},
	{"path": "res://levels/level_6.tscn", "title": "Auto scaling"},
	{"path": "res://levels/endless.tscn", "title": "Endless", "endless": true},
]


static func index_of(path: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i].path == path:
			return i
	return -1


static func unlocked() -> int:
	return LEVELS.size() - 1


static func done(index: int) -> bool:
	return index in _load().get_value("progress", "done", [])


static func stars(index: int) -> int:
	return int(_load().get_value("stars", str(index), 0))


static func finish(index: int, earned := 1) -> void:
	if index < 0:
		return
	var cfg := _load()
	cfg.set_value("stars", str(index), maxi(stars(index), earned))
	var finished: Array = cfg.get_value("progress", "done", [])
	if index not in finished:
		finished.append(index)
	cfg.set_value("progress", "done", finished)
	cfg.save(FILE)


static func endless(index: int) -> bool:
	return LEVELS[index].get("endless", false)


static func best_time() -> float:
	return float(_load().get_value("endless", "time", 0.0))


static func best_wave() -> int:
	return int(_load().get_value("endless", "wave", 0))


static func record_endless(time: float, wave: int) -> void:
	var cfg := _load()
	cfg.set_value("endless", "time", maxf(best_time(), time))
	cfg.set_value("endless", "wave", maxi(best_wave(), wave))
	cfg.save(FILE)


static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	return cfg
