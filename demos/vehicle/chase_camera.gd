extends Camera3D
## Smooth chase camera. Lives as a child of the car but sets `top_level`, so
## it ignores the parent transform and follows with lag instead of being
## rigidly attached (which feels nauseating when the car bumps and rolls).

@export var fltDistance := 6.5
@export var fltHeight := 2.4
@export var fltLookAhead := 3.0
@export var fltFollowSpeed := 6.0
@export var fltRotateSpeed := 4.0
## VehicleBody3D drives along +Z. Untick for targets that face -Z.
@export var bolTargetFacesPositiveZ := true
## Where to read velocity from. Empty = the parent, if it's a RigidBody3D.
## (The rolling-ball car's visual model isn't a physics body; its ball is.)
@export var nodVelocityBody: RigidBody3D

var _vc3Dir := Vector3.FORWARD  ## smoothed, flattened "forward" of the target

@onready var nodTarget: Node3D = get_parent()


func _ready() -> void:
	top_level = true
	_vc3Dir = _target_forward()
	_update(1.0)


func _physics_process(fltDelta: float) -> void:
	_update(fltDelta)


func _target_forward() -> Vector3:
	var vc3Forward := nodTarget.global_basis.z if bolTargetFacesPositiveZ else -nodTarget.global_basis.z
	vc3Forward.y = 0.0
	return vc3Forward.normalized() if vc3Forward.length_squared() > 0.001 else _vc3Dir


func _update(fltDelta: float) -> void:
	var vc3DesiredDir := _target_forward()
	# When moving forward, follow the velocity direction so drifts look nice.
	var nodBody := nodVelocityBody if nodVelocityBody else nodTarget as RigidBody3D
	if nodBody:
		var vc3Flat := Vector3(nodBody.linear_velocity.x, 0, nodBody.linear_velocity.z)
		if vc3Flat.length() > 3.0 and vc3Flat.dot(vc3DesiredDir) > 0.0:
			vc3DesiredDir = vc3Flat.normalized()
	_vc3Dir = _vc3Dir.slerp(vc3DesiredDir, 1.0 - exp(-fltRotateSpeed * fltDelta)).normalized()
	var vc3Desired := nodTarget.global_position - _vc3Dir * fltDistance + Vector3.UP * fltHeight
	global_position = global_position.lerp(vc3Desired, 1.0 - exp(-fltFollowSpeed * fltDelta))
	var vc3LookPoint := nodTarget.global_position + _vc3Dir * fltLookAhead + Vector3.UP
	if global_position.distance_squared_to(vc3LookPoint) > 0.01:
		look_at(vc3LookPoint, Vector3.UP)
