extends Node
## Detects OpenXR + Meta passthrough at startup and configures transparent background when available.

var is_xr := false
var passthrough := false
var interface: XRInterface
var room_fixtures: Dictionary = {}
var manual_fixtures: Dictionary = {}
var room_anchors := 0


func _ready() -> void:
	interface = XRServer.find_interface("OpenXR")
	is_xr = interface != null and interface.is_initialized()
	if not is_xr:
		print("XRMode: desktop")
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_viewport().use_xr = true
	if XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in interface.get_supported_environment_blend_modes():
		get_viewport().transparent_bg = true
		interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
		passthrough = true
	print("XRMode: XR, passthrough %s" % ("on" if passthrough else "unavailable"))


func apply_environment(env: Environment, hide: Array[Node3D] = []) -> void:
	if not passthrough:
		return
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	env.glow_enabled = false
	for node in hide:
		node.visible = false
