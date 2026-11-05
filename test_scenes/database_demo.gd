extends Node3D
## Database demo: sky traffic -> load balancer -> Server A (has the data) and Server B (new, empty).
## Without the database, GETs that land on Server B come back as red errors.
## Press C to connect both servers to the database (and again to disconnect).

@onready var _servers: Array[Server] = [$ServerA, $ServerB]
@onready var _database: Database = $Database
@onready var _hint: Label3D = $Hint


func _ready() -> void:
	GameState.start_run()
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		toggle_database()


func toggle_database() -> void:
	var connect := _servers[0].database() == null
	for s in _servers:
		if connect:
			s.connect_to(_database)
		else:
			s.disconnect_from(_database)
	_update_hint()


func _update_hint() -> void:
	_hint.text = "Database connected: every server sees the same data.\nPress C to disconnect." if _servers[0].database() \
		else "No database: each server only knows what was written to it.\nPress C to connect the database."
