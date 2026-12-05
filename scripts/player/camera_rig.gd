extends Node3D
## Third-person orbit camera that follows a target. Rotate with drag (touch) or Q/E / arrow keys (desktop).

var target: Node3D
var yaw: float = 0.0
var pitch: float = -0.38
var distance: float = 6.5
var cam: Camera3D
var _shake: float = 0.0
var _pivot: Node3D


func _ready() -> void:
	add_to_group("camera_rig")
	_pivot = Node3D.new()
	add_child(_pivot)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.1
	cam.far = 140.0
	cam.current = true
	_pivot.add_child(cam)
	_apply()


func rotate_view(delta: Vector2) -> void:
	yaw -= delta.x * 0.006
	pitch = clampf(pitch - delta.y * 0.004, -1.05, -0.12)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if target != null and is_instance_valid(target):
		global_position = global_position.lerp(target.global_position + Vector3(0, 1.4, 0), clampf(delta * 9.0, 0.0, 1.0))
	var kx: float = Input.get_axis(&"ui_left", &"ui_right")
	if Input.is_physical_key_pressed(KEY_Q):
		kx -= 1.0
	if Input.is_physical_key_pressed(KEY_E):
		kx += 1.0
	if kx != 0.0:
		yaw -= kx * delta * 2.0
	_apply()
	if _shake > 0.0:
		cam.h_offset = randf_range(-_shake, _shake)
		cam.v_offset = randf_range(-_shake, _shake)
		_shake = maxf(0.0, _shake - delta * 1.2)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0


func _apply() -> void:
	rotation = Vector3(0, yaw, 0)
	_pivot.rotation = Vector3(pitch, 0, 0)
	cam.position = Vector3(0, 0, distance)
