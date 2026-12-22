class_name BallCar
extends Node3D
## Arcade car using the "rolling ball" method (as used by many kart racers).
##
## The physics is just ONE sphere (RigidBody3D) that we push forward. The car
## model is purely visual: every frame it moves to the ball's position, turns
## with steering, and tilts to match the ground under it. Compared with
## VehicleBody3D you get:
##   + very stable, never flips, easy to tune, great on bumpy/curved tracks
##   + drifting and "kart" handling come almost for free
##   - not a real simulation (no suspension, weight transfer, wheel slip)
##
## Scene layout (ball_car.tscn):
##   BallCar (Node3D, this script - stays where it was placed)
##   ├─ Ball (RigidBody3D, SphereShape3D)    <- the only physics object
##   └─ Model (Node3D, top_level)           <- follows the ball, visual only
##      ├─ Body/Cabin/wheels (MeshInstance3D)
##      ├─ EnterArea (Area3D)                <- easy target for the E prompt
##      └─ ChaseCamera (Camera3D)

signal driver_entered(driver: Node)
signal driver_exited(driver: Node)
signal speed_changed(kmh: float)

@export var acceleration := 22.0        ## m/s² pushed into the ball at full throttle
@export var top_speed_kmh := 110.0
@export var reverse_factor := 0.5
@export var steering_deg_per_sec := 110.0
@export var turn_stop_speed := 1.0      ## below this speed (m/s) the car can't turn
@export var ground_align_speed := 10.0
@export var body_lean_deg := 6.0        ## visual roll into corners
@export var model_offset := Vector3(0, -1.0, 0)  ## model origin relative to ball centre
@export var show_ball := false          ## debug: see the sphere doing the work

var driver: Node = null
var _entered_frame := -1
var _steer := 0.0
var _throttle := 0.0
var _wheel_spin := 0.0

@onready var ball: RigidBody3D = $Ball
@onready var model: Node3D = $Model
@onready var body: Node3D = $Model/Body
@onready var camera: Camera3D = $Model/ChaseCamera
@onready var _front_wheels: Array[Node3D] = [$Model/WheelFL, $Model/WheelFR]
@onready var _all_wheels: Array[Node3D] = [$Model/WheelFL, $Model/WheelFR, $Model/WheelRL, $Model/WheelRR]


func _ready() -> void:
	add_to_group(&"interactable")
	model.top_level = true  # we position it ourselves, in world space
	model.global_transform = Transform3D(global_basis, ball.global_position + model_offset)
	ball.top_level = true
	$Ball/Debug.visible = show_ball
	camera.velocity_body = ball
	# The player's interaction ray must not count the ball as "something to drive"
	# from below; the EnterArea around the body is the target.


# --- interactable contract (same as Car) ---------------------------------

func get_interaction_prompt() -> String:
	return "Drive (rolling-ball car)"


func can_interact(_interactor: Node) -> bool:
	return driver == null


func interact(interactor: Node) -> void:
	driver = interactor
	_entered_frame = Engine.get_process_frames()
	camera.make_current()
	driver_entered.emit(driver)


func exit() -> void:
	var old := driver
	driver = null
	driver_exited.emit(old)


func get_exit_position() -> Vector3:
	return model.global_position + model.global_basis.x * 2.2 + Vector3.UP * 0.2


func get_exit_yaw() -> float:
	return model.global_rotation.y  # model faces -Z, same as the player


# --- driving -------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if driver == null:
		return
	if event.is_action_pressed(&"interact") and Engine.get_process_frames() != _entered_frame:
		exit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"reset"):
		reset_upright()


func _physics_process(delta: float) -> void:
	_throttle = 0.0
	var steer_input := 0.0
	if driver:
		_throttle = Input.get_action_strength(&"move_forward") - Input.get_action_strength(&"move_back") * reverse_factor
		steer_input = Input.get_axis(&"move_right", &"move_left")

	# 1. Push the ball along the car's forward direction (ignore its vertical part
	#    on slopes so hills don't launch it).
	var forward := -model.global_basis.z
	var limiter := 1.0 - clampf(ball.linear_velocity.length() * 3.6 / top_speed_kmh, 0.0, 1.0)
	ball.apply_central_force(forward * _throttle * acceleration * limiter * ball.mass)

	# 2. Keep the model on the ball.
	model.global_position = ball.global_position + model_offset

	# 3. Steering rotates the MODEL; the push direction follows next frame.
	#    Turning depends on speed (and flips when reversing), like a real car.
	var forward_speed := forward.dot(ball.linear_velocity)
	_steer = move_toward(_steer, steer_input, delta * 5.0)
	if absf(forward_speed) > turn_stop_speed:
		var turn := deg_to_rad(steering_deg_per_sec) * _steer * delta * signf(forward_speed)
		model.global_basis = Basis(model.global_basis.y, turn) * model.global_basis

	# 4. Align to the ground under the ball.
	var query := PhysicsRayQueryParameters3D.create(ball.global_position, ball.global_position + Vector3.DOWN * 2.0, Layers.WORLD, [ball.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var target_up: Vector3 = hit.normal if not hit.is_empty() else Vector3.UP
	_align_up(target_up, delta)

	# 5. Cosmetics: lean, wheel spin, front wheel steer.
	body.rotation.z = lerp_angle(body.rotation.z, deg_to_rad(body_lean_deg) * -_steer * clampf(forward_speed / 15.0, -1.0, 1.0), 1.0 - exp(-6.0 * delta))
	_wheel_spin += forward_speed * delta / 0.38
	for w in _all_wheels:
		w.rotation.x = -_wheel_spin
	for w in _front_wheels:
		w.rotation.y = deg_to_rad(25.0) * _steer
	speed_changed.emit(ball.linear_velocity.length() * 3.6)


func _align_up(up: Vector3, delta: float) -> void:
	var b := model.global_basis
	var new_basis := b
	new_basis.y = up
	new_basis.x = -b.z.cross(up)
	new_basis = new_basis.orthonormalized()
	# Interpolate rotations with quaternions (slerp) - lerping Basis directly skews it.
	var q := b.get_rotation_quaternion().slerp(new_basis.get_rotation_quaternion(), 1.0 - exp(-ground_align_speed * delta))
	model.global_basis = Basis(q)


func reset_upright() -> void:
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.global_position += Vector3.UP * 1.0
	model.global_basis = Basis(Vector3.UP, model.global_rotation.y)
