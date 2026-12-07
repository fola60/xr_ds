class_name DeviceSetting
extends RefCounted

enum Kind { TOGGLE, CHOICE }

var kind := Kind.TOGGLE
var icons: Array[StringName] = []

var _getter: Callable
var _setter: Callable


static func toggle(icon: StringName, getter: Callable, setter: Callable) -> DeviceSetting:
	var setting := DeviceSetting.new()
	setting.icons = [icon]
	setting._getter = getter
	setting._setter = setter
	return setting


static func choice(choices: Array[StringName], getter: Callable, setter: Callable) -> DeviceSetting:
	var setting := DeviceSetting.new()
	setting.kind = Kind.CHOICE
	setting.icons = choices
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
