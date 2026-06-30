extends Node3D

@export var distance: float = 0.75
@export var min_distance: float = 0.3
@export var max_distance: float = 2.0
@export var pitch_deg: float = 50.0
@export var yaw_deg: float = 0.0
@export var pivot: Vector3 = Vector3(0, 0.02, 0)
@export var rotate_speed: float = 0.4
@export var zoom_step: float = 0.08

var _camera: Camera3D
var _dragging: bool = false

func _ready() -> void:
	_camera = $Camera3D
	_apply()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clamp(distance - zoom_step, min_distance, max_distance)
			_apply()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clamp(distance + zoom_step, min_distance, max_distance)
			_apply()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		yaw_deg -= mm.relative.x * rotate_speed
		pitch_deg = clamp(pitch_deg - mm.relative.y * rotate_speed, 5.0, 85.0)
		_apply()

func _apply() -> void:
	position = pivot
	rotation = Vector3(deg_to_rad(-pitch_deg), deg_to_rad(yaw_deg), 0)
	if _camera:
		_camera.position = Vector3(0, 0, distance)
		_camera.look_at(pivot, Vector3.UP)
