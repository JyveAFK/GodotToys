class_name PlayerThirdPerson
extends CharacterBody3D
## Third-person controller with an orbit camera.
##
## Key ideas:
##   * Movement is relative to the CAMERA's yaw, not the body, so "forward"
##     always means "away from the camera".
##   * The visual model rotates smoothly toward the movement direction with
##     lerp_angle (which handles the -PI/PI wrap-around).
##   * The camera rig is a SpringArm3D: it shortens automatically when a wall
##     gets between the player and the camera.
##
## Scene layout (player_third_person.tscn):
##   PlayerThirdPerson (CharacterBody3D)
##   ├─ CollisionShape3D
##   ├─ Model (Node3D)          <- rotates to face movement
##   │  ├─ Body (MeshInstance3D)
##   │  └─ Nose (MeshInstance3D) shows which way is forward
##   └─ CameraPivot (Node3D)    <- yaw (Y) and pitch (X) from mouse
##      └─ SpringArm3D
##         └─ Camera3D

@export var fltSpeed := 6.0
@export var fltSprintSpeed := 10.0
@export var fltAcceleration := 10.0
@export var fltJumpVelocity := 5.0
@export var fltTurnSpeed := 12.0
@export_range(-89, 0) var fltMinPitchDeg := -70.0
@export_range(0, 89) var fltMaxPitchDeg := 40.0
@export var fltZoomMin := 2.0
@export var fltZoomMax := 10.0
@export var fltGamepadLookSpeed := 3.0

var _fltGravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var nodModel: Node3D = $Model
@onready var nodCameraPivot: Node3D = $CameraPivot
@onready var nodSpringArm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var nodCamera: Camera3D = $CameraPivot/SpringArm3D/Camera3D


func _ready() -> void:
	nodSpringArm.add_excluded_object(get_rid())  # don't collide the camera with ourselves
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit((resEvent as InputEventMouseMotion).screen_relative * Settings.fltMouseSensitivity * 0.01)
	elif resEvent is InputEventMouseButton and resEvent.pressed:
		var resInputEventMouseButton := resEvent as InputEventMouseButton
		if resInputEventMouseButton.button_index == MOUSE_BUTTON_WHEEL_UP:
			nodSpringArm.spring_length = maxf(nodSpringArm.spring_length - 0.5, fltZoomMin)
		elif resInputEventMouseButton.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			nodSpringArm.spring_length = minf(nodSpringArm.spring_length + 0.5, fltZoomMax)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _orbit(vc2Amount: Vector2) -> void:
	nodCameraPivot.rotation.y -= vc2Amount.x
	var fltPitchDir := 1.0 if Settings.bolInvertY else -1.0
	nodCameraPivot.rotation.x = clampf(nodCameraPivot.rotation.x + vc2Amount.y * fltPitchDir,
		deg_to_rad(fltMinPitchDeg), deg_to_rad(fltMaxPitchDeg))


func _physics_process(fltDelta: float) -> void:
	var vc2Stick := InputSetup.get_look_vector()
	if vc2Stick != Vector2.ZERO:
		_orbit(vc2Stick * fltGamepadLookSpeed * fltDelta)

	if not is_on_floor():
		velocity.y -= _fltGravity * fltDelta
	elif Input.is_action_just_pressed(&"jump"):
		velocity.y = fltJumpVelocity

	var vc2Input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	# Rotate the input by the camera's yaw only (ignore pitch, or looking down slows you).
	var vc3Direction := Vector3(vc2Input.x, 0, vc2Input.y).rotated(Vector3.UP, nodCameraPivot.rotation.y)
	var fltTargetSpeed := fltSprintSpeed if Input.is_action_pressed(&"sprint") else fltSpeed
	var vc3Horizontal := Vector3(velocity.x, 0, velocity.z)
	vc3Horizontal = vc3Horizontal.lerp(vc3Direction * fltTargetSpeed, 1.0 - exp(-fltAcceleration * fltDelta))
	velocity.x = vc3Horizontal.x
	velocity.z = vc3Horizontal.z
	move_and_slide()

	# Face the direction we're moving. atan2(x, z) gives the yaw of a direction
	# vector; the model's forward is -Z, hence the negated components.
	if vc3Direction.length_squared() > 0.01:
		var fltTargetYaw := atan2(-vc3Direction.x, -vc3Direction.z)
		nodModel.rotation.y = lerp_angle(nodModel.rotation.y, fltTargetYaw, 1.0 - exp(-fltTurnSpeed * fltDelta))
