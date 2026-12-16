class_name CameraController
extends Camera2D
## WASD / ok tuşlarıyla kaydırma, fare tekerleğiyle yumuşak zoom.

@export var pan_speed: float = 900.0
@export var zoom_step: float = 1.12
@export var min_zoom: float = 0.18
@export var max_zoom: float = 1.6
@export var zoom_smoothing: float = 10.0

var _target_zoom: float = 1.0


func _ready() -> void:
	_target_zoom = zoom.x


func _process(delta: float) -> void:
	var dir: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir != Vector2.ZERO:
		# Uzaklaştıkça daha hızlı kaydır (ekran hızı sabit kalır).
		position += dir.normalized() * pan_speed * delta / zoom.x
		_clamp_to_limits()

	var z: float = lerpf(zoom.x, _target_zoom, clampf(zoom_smoothing * delta, 0.0, 1.0))
	zoom = Vector2(z, z)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_target_zoom(_target_zoom * zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_target_zoom(_target_zoom / zoom_step)


func focus_on(world_pos: Vector2) -> void:
	position = world_pos
	_clamp_to_limits()


func _set_target_zoom(value: float) -> void:
	_target_zoom = clampf(value, min_zoom, max_zoom)


func _clamp_to_limits() -> void:
	position.x = clampf(position.x, limit_left, limit_right)
	position.y = clampf(position.y, limit_top, limit_bottom)
