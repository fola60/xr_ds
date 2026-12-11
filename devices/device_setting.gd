class_name DeviceSetting
extends RefCounted

enum Kind { TOGGLE, CHOICE }

var kind := Kind.TOGGLE
var icons: Array[StringName] = []
var labels: Array[String] = [] ## Spelled-out names; settings with them show as text buttons on the screen.

var _getter: Callable
var _setter: Callable


static func toggle(icon: StringName, getter: Callable, setter: Callable, label := "") -> DeviceSetting:
	var setting := DeviceSetting.new()
	setting.icons = [icon]
	if not label.is_empty():
		setting.labels = [label]
	setting._getter = getter
	setting._setter = setter
	return setting


static func choice(choices: Array[StringName], getter: Callable, setter: Callable, names: Array[String] = []) -> DeviceSetting:
	var setting := DeviceSetting.new()
	setting.kind = Kind.CHOICE
	setting.icons = choices
	setting.labels = names
	setting._getter = getter
	setting._setter = setter
	return setting


func value() -> int:
	return int(_getter.call())


func choose(index: int) -> void:
	if kind == Kind.TOGGLE:
		_setter.call(index == 1)
	else:
		_setter.call(index)
