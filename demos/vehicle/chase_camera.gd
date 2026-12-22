extends Camera3D
## Smooth chase camera. Lives as a child of the car but sets `top_level`, so
## it ignores the parent transform and follows with lag instead of being
## rigidly attached (which feels nauseating when the car bumps and rolls).

@export var distance := 6.5
@export var height := 2.4
@export var look_ahead := 3.0
@export var follow_speed := 6.0
@export var rotate_speed := 4.0
## VehicleBody3D drives along +Z. Untick for targets that face -Z.
@export var target_faces_positive_z := true
## Where to read velocity from. Empty = the parent, if it's a RigidBody3D.
## (The rolling-ball car's visual model isn't a physics body; its ball is.)
@export var velocity_body: RigidBody3D

var _dir := Vector3.FORWARD  ## smoothed, flattened "forward" of the target

@onready var target: Node3D = get_parent()


func _ready() -> void:
	top_level = true
	_dir = _target_forward()
	_update(1.0)


func _physics_process(delta: float) -> void:
	_update(delta)


func _target_forward() -> Vector3:
	var f := target.global_basis.z if target_faces_positive_z else -target.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.001 else _dir


func _update(delta: float) -> void:
	var desired_dir := _target_forward()
	# When moving forward, follow the velocity direction so drifts look nice.
	var body := velocity_body if velocity_body else target as RigidBody3D
	if body:
		var flat := Vector3(body.linear_velocity.x, 0, body.linear_velocity.z)
		if flat.length() > 3.0 and flat.dot(desired_dir) > 0.0:
			desired_dir = flat.normalized()
	_dir = _dir.slerp(desired_dir, 1.0 - exp(-rotate_speed * delta)).normalized()
	var desired := target.global_position - _dir * distance + Vector3.UP * height
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))
	var look_point := target.global_position + _dir * look_ahead + Vector3.UP
	if global_position.distance_squared_to(look_point) > 0.01:
		look_at(look_point, Vector3.UP)
