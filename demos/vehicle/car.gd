class_name Car
extends VehicleBody3D
## Drivable car using Godot's built-in raycast vehicle (VehicleBody3D + VehicleWheel3D).
##
## Controls: throttle/brake/steer from the move_* actions, handbrake, reset.
## The car is "interactable": the on-foot player walks up and presses E to get
## in (see vehicle_demo.gd). While driving, E gets out again.
##
## Tuning notes (the bits that make or break a VehicleBody3D):
##   * Lower the centre of mass (center_of_mass_mode = custom) or it flips.
##   * engine_force is per driven wheel, in Newtons-ish; scale with mass.
##   * Reduce steering at speed or it's twitchy on the highway.
##   * Handbrake = lower rear wheel friction_slip for drifts.
##   * VehicleBody3D drives along +Z (unlike cameras/characters, which face -Z),
##     so model your car with its nose pointing +Z.

signal driver_entered(nodDriver: Node)
signal driver_exited(nodDriver: Node)
signal speed_changed(kmh: float)

@export var fltMaxEngineForce := 3000.0
@export var fltMaxBrake := 12.0
@export var fltMaxSteerDeg := 32.0
@export var fltSteerSpeed := 3.0            ## how fast the wheels turn (radians/sec-ish)
@export var fltHighSpeedSteerScale := 0.35 ## steering multiplier at top speed
@export var fltTopSpeedKmh := 120.0
@export var fltGrip := 3.0
@export var fltHandbrakeGrip := 0.9

var nodDriver: Node = null
var _intEnteredFrame := -1  ## ignore the key press that got us in
var _nodRearWheelArray: Array[VehicleWheel3D] = []

@onready var nodCamera: Camera3D = $ChaseCamera


func _ready() -> void:
	add_to_group(&"interactable")
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.3, 0)
	for nodChild in get_children():
		if nodChild is VehicleWheel3D:
			var nodVehicleWheel3D := nodChild as VehicleWheel3D
			nodVehicleWheel3D.wheel_friction_slip = fltGrip
			if nodVehicleWheel3D.use_as_traction:
				_nodRearWheelArray.append(nodVehicleWheel3D)


# --- interactable contract ----------------------------------------------


func get_interaction_prompt() -> String:
	return "Drive"


func can_interact(_nodInteractor: Node) -> bool:
	return nodDriver == null


func interact(nodInteractor: Node) -> void:
	enter(nodInteractor)


func enter(nodNewDriver: Node) -> void:
	nodDriver = nodNewDriver
	_intEnteredFrame = Engine.get_process_frames()
	nodCamera.make_current()
	driver_entered.emit(nodDriver)


func exit() -> void:
	var nodOld := nodDriver
	nodDriver = null
	brake = fltMaxBrake * 0.5
	engine_force = 0.0
	driver_exited.emit(nodOld)


func get_exit_yaw() -> float:
	return global_rotation.y + PI  # car forward is +Z, the player's is -Z


## Where the driver appears when getting out: beside the driver's door.
func get_exit_position() -> Vector3:
	return global_position + global_basis.x * 2.0 + Vector3.UP * 0.2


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
	var fltKmh := linear_velocity.length() * 3.6
	speed_changed.emit(fltKmh)
	if nodDriver == null:
		steering = move_toward(steering, 0.0, fltSteerSpeed * fltDelta)
		return

	var fltThrottle := Input.get_action_strength(&"move_forward") - Input.get_action_strength(&"move_back")
	var fltForwardSpeed := global_basis.z.dot(linear_velocity)  # + forward, - reversing

	# Pressing "back" while rolling forward brakes; once (nearly) stopped it reverses.
	if fltThrottle < 0.0 and fltForwardSpeed > 1.0:
		engine_force = 0.0
		brake = fltMaxBrake * -fltThrottle
	elif fltThrottle > 0.0 and fltForwardSpeed < -1.0:
		engine_force = 0.0
		brake = fltMaxBrake * fltThrottle
	else:
		brake = 0.0
		var fltLimiter := 1.0 - clampf(absf(fltKmh) / fltTopSpeedKmh, 0.0, 1.0)
		engine_force = fltThrottle * fltMaxEngineForce * fltLimiter

	# Note the sign: in Godot +steering turns left, so "move_left" is positive.
	var fltSteerInput := Input.get_axis(&"move_right", &"move_left")
	var fltSpeedFactor := lerpf(1.0, fltHighSpeedSteerScale, clampf(fltKmh / fltTopSpeedKmh, 0.0, 1.0))
	var fltTarget := deg_to_rad(fltMaxSteerDeg) * fltSteerInput * fltSpeedFactor
	steering = move_toward(steering, fltTarget, fltSteerSpeed * fltDelta)

	var bolHand := Input.is_action_pressed(&"handbrake")
	for nodVehicleWheel3D in _nodRearWheelArray:
		nodVehicleWheel3D.wheel_friction_slip = fltHandbrakeGrip if bolHand else fltGrip
	if bolHand:
		brake = maxf(brake, fltMaxBrake * 0.3)


## Flips the car back onto its wheels (stuck on its roof).
func reset_upright() -> void:
	var fltYaw := global_rotation.y
	global_transform = Transform3D(Basis(Vector3.UP, fltYaw), global_position + Vector3.UP * 1.5)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
