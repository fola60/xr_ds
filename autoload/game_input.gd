extends Node
## Unified menu, restart, and recenter input bridge for Quest controllers (B/Y, Menu) and desktop keys (R, Esc).

signal restart_requested
signal menu_requested
signal recenter_requested

const RESTART_HOLD := 1.0

var quick_restart := false
var restart_progress := 0.0

var _restart_held := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if XRMode.is_xr:
		XRMode.interface.pose_recentered.connect(recenter_requested.emit)


func add_controller(controller: XRController3D) -> void:
	controller.button_pressed.connect(_on_button.bind(true))
	controller.button_released.connect(_on_button.bind(false))


func _process(delta: float) -> void:
	if not _restart_held:
		restart_progress = 0.0
		return
	restart_progress += delta / RESTART_HOLD
	if restart_progress >= 1.0:
		_restart()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				_restart()
			KEY_ESCAPE:
				menu_requested.emit()


func _on_button(action: String, down: bool) -> void:
	match action:
		"by_button":
			_restart_held = down
			if down and quick_restart:
				_restart()
		"menu_button":
			if down:
				menu_requested.emit()


func _restart() -> void:
	_restart_held = false
	restart_progress = 0.0
	restart_requested.emit()
