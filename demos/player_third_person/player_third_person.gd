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

@export var speed := 6.0
@export var sprint_speed := 10.0
@export var acceleration := 10.0
@export var jump_velocity := 5.0
@export var turn_speed := 12.0
@export_range(-89, 0) var min_pitch_deg := -70.0
@export_range(0, 89) var max_pitch_deg := 40.0
@export var zoom_min := 2.0
@export var zoom_max := 10.0
@export var gamepad_look_speed := 3.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var model: Node3D = $Model
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D


func _ready() -> void:
	spring_arm.add_excluded_object(get_rid())  # don't collide the camera with ourselves
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit((event as InputEventMouseMotion).screen_relative * Settings.mouse_sensitivity * 0.01)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = maxf(spring_arm.spring_length - 0.5, zoom_min)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = minf(spring_arm.spring_length + 0.5, zoom_max)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _orbit(amount: Vector2) -> void:
	camera_pivot.rotation.y -= amount.x
	var pitch_dir := 1.0 if Settings.invert_y else -1.0
	camera_pivot.rotation.x = clampf(camera_pivot.rotation.x + amount.y * pitch_dir,
		deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))


func _physics_process(delta: float) -> void:
	var stick := InputSetup.get_look_vector()
	if stick != Vector2.ZERO:
		_orbit(stick * gamepad_look_speed * delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed(&"jump"):
		velocity.y = jump_velocity

	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	# Rotate the input by the camera's yaw only (ignore pitch, or looking down slows you).
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_pivot.rotation.y)
	var target_speed := sprint_speed if Input.is_action_pressed(&"sprint") else speed
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	horizontal = horizontal.lerp(direction * target_speed, 1.0 - exp(-acceleration * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()

	# Face the direction we're moving. atan2(x, z) gives the yaw of a direction
	# vector; the model's forward is -Z, hence the negated components.
	if direction.length_squared() > 0.01:
		var target_yaw := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))
