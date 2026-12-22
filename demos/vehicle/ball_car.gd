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

signal driver_entered(nodDriver: Node)
signal driver_exited(nodDriver: Node)
signal speed_changed(kmh: float)

@export var fltAcceleration := 22.0        ## m/s² pushed into the ball at full throttle
@export var fltTopSpeedKmh := 110.0
@export var fltReverseFactor := 0.5
@export var fltSteeringDegPerSec := 110.0
@export var fltTurnStopSpeed := 1.0      ## below this speed (m/s) the car can't turn
@export var fltGroundAlignSpeed := 10.0
@export var fltBodyLeanDeg := 6.0        ## visual roll into corners
@export var vc3ModelOffset := Vector3(0, -1.0, 0)  ## model origin relative to ball centre
@export var bolShowBall := false          ## debug: see the sphere doing the work

var nodDriver: Node = null
var _intEnteredFrame := -1
var _fltSteer := 0.0
var _fltThrottle := 0.0
var _fltWheelSpin := 0.0

@onready var nodBall: RigidBody3D = $Ball
@onready var nodModel: Node3D = $Model
@onready var nodBody: Node3D = $Model/Body
@onready var nodCamera: Camera3D = $Model/ChaseCamera
@onready var _nodFrontWheelArray: Array[Node3D] = [$Model/WheelFL, $Model/WheelFR]
@onready var _nodAllWheelArray: Array[Node3D] = [$Model/WheelFL, $Model/WheelFR, $Model/WheelRL, $Model/WheelRR]


func _ready() -> void:
	add_to_group(&"interactable")
	nodModel.top_level = true  # we position it ourselves, in world space
	nodModel.global_transform = Transform3D(global_basis, nodBall.global_position + vc3ModelOffset)
	nodBall.top_level = true
	$Ball/Debug.visible = bolShowBall
	nodCamera.nodVelocityBody = nodBall
	# The player's interaction ray must not count the ball as "something to drive"
	# from below; the EnterArea around the body is the target.


# --- interactable contract (same as Car) ---------------------------------

func get_interaction_prompt() -> String:
	return "Drive (rolling-ball car)"


func can_interact(_nodInteractor: Node) -> bool:
	return nodDriver == null


func interact(nodInteractor: Node) -> void:
	nodDriver = nodInteractor
	_intEnteredFrame = Engine.get_process_frames()
	nodCamera.make_current()
	driver_entered.emit(nodDriver)


func exit() -> void:
	var nodOld := nodDriver
	nodDriver = null
	driver_exited.emit(nodOld)


func get_exit_position() -> Vector3:
	return nodModel.global_position + nodModel.global_basis.x * 2.2 + Vector3.UP * 0.2


func get_exit_yaw() -> float:
	return nodModel.global_rotation.y  # model faces -Z, same as the player


# --- driving -------------------------------------------------------------

func _unhandled_input(resEvent: InputEvent) -> void:
	if nodDriver == null:
		return
	if resEvent.is_action_pressed(&"interact") and Engine.get_process_frames() != _intEnteredFrame:
		exit()
		get_viewport().set_input_as_handled()
	elif resEvent.is_action_pressed(&"reset"):
		reset_upright()


func _physics_process(fltDelta: float) -> void:
	_fltThrottle = 0.0
	var fltSteerInput := 0.0
	if nodDriver:
		_fltThrottle = Input.get_action_strength(&"move_forward") - Input.get_action_strength(&"move_back") * fltReverseFactor
		fltSteerInput = Input.get_axis(&"move_right", &"move_left")

	# 1. Push the ball along the car's forward direction (ignore its vertical part
	#    on slopes so hills don't launch it).
	var vc3Forward := -nodModel.global_basis.z
	var fltLimiter := 1.0 - clampf(nodBall.linear_velocity.length() * 3.6 / fltTopSpeedKmh, 0.0, 1.0)
	nodBall.apply_central_force(vc3Forward * _fltThrottle * fltAcceleration * fltLimiter * nodBall.mass)

	# 2. Keep the model on the ball.
	nodModel.global_position = nodBall.global_position + vc3ModelOffset

	# 3. Steering rotates the MODEL; the push direction follows next frame.
	#    Turning depends on speed (and flips when reversing), like a real car.
	var fltForwardSpeed := vc3Forward.dot(nodBall.linear_velocity)
	_fltSteer = move_toward(_fltSteer, fltSteerInput, fltDelta * 5.0)
	if absf(fltForwardSpeed) > fltTurnStopSpeed:
		var fltTurn := deg_to_rad(fltSteeringDegPerSec) * _fltSteer * fltDelta * signf(fltForwardSpeed)
		nodModel.global_basis = Basis(nodModel.global_basis.y, fltTurn) * nodModel.global_basis

	# 4. Align to the ground under the ball.
	var objQuery := PhysicsRayQueryParameters3D.create(nodBall.global_position, nodBall.global_position + Vector3.DOWN * 2.0, Layers.WORLD, [nodBall.get_rid()])
	var dicHit := get_world_3d().direct_space_state.intersect_ray(objQuery)
	var vc3TargetUp: Vector3 = dicHit.normal if not dicHit.is_empty() else Vector3.UP
	_align_up(vc3TargetUp, fltDelta)

	# 5. Cosmetics: lean, wheel spin, front wheel steer.
	nodBody.rotation.z = lerp_angle(nodBody.rotation.z, deg_to_rad(fltBodyLeanDeg) * -_fltSteer * clampf(fltForwardSpeed / 15.0, -1.0, 1.0), 1.0 - exp(-6.0 * fltDelta))
	_fltWheelSpin += fltForwardSpeed * fltDelta / 0.38
	for nodNode3D in _nodAllWheelArray:
		nodNode3D.rotation.x = -_fltWheelSpin
	for nodNode3D in _nodFrontWheelArray:
		nodNode3D.rotation.y = deg_to_rad(25.0) * _fltSteer
	speed_changed.emit(nodBall.linear_velocity.length() * 3.6)


func _align_up(vc3Up: Vector3, fltDelta: float) -> void:
	var trnCurrent := nodModel.global_basis
	var trnNewBasis := trnCurrent
	trnNewBasis.y = vc3Up
	trnNewBasis.x = -trnCurrent.z.cross(vc3Up)
	trnNewBasis = trnNewBasis.orthonormalized()
	# Interpolate rotations with quaternions (slerp) - lerping Basis directly skews it.
	var trnBlended := trnCurrent.get_rotation_quaternion().slerp(trnNewBasis.get_rotation_quaternion(), 1.0 - exp(-fltGroundAlignSpeed * fltDelta))
	nodModel.global_basis = Basis(trnBlended)


func reset_upright() -> void:
	nodBall.linear_velocity = Vector3.ZERO
	nodBall.angular_velocity = Vector3.ZERO
	nodBall.global_position += Vector3.UP * 1.0
	nodModel.global_basis = Basis(Vector3.UP, nodModel.global_rotation.y)
