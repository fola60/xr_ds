class_name Goal
extends RefCounted
## One win condition evaluated each frame; supports optional consecutive hold duration and latching (keep).

var text: String
var done := false

var _check: Callable
var _progress: Callable
var _hold: float
var _held := 0.0
var _keep: bool


func _init(label: String, check: Callable, progress := Callable(), hold := 0.0, keep := true) -> void:
	text = label
	_check = check
	_progress = progress
	_hold = hold
	_keep = keep


func update(delta: float) -> void:
	if done and _keep:
		return
	var met: bool = _check.call()
	_held = _held + delta if met else 0.0
	done = met and _held >= _hold


func progress() -> String:
	if done:
		return ""
	if not _progress.is_null():
		var shown: String = _progress.call()
		if _hold > 0.0 and _held > 0.0:
			return "%s · %ds" % [shown, ceili(_hold - _held)]
		return shown
	return "%ds left" % ceili(_hold - _held) if _hold > 0.0 else ""
