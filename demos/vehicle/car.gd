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

signal driver_entered(driver: Node)
signal driver_exited(driver: Node)
signal speed_changed(kmh: float)

@export var max_engine_force := 3000.0
@export var max_brake := 12.0
@export var max_steer_deg := 32.0
@export var steer_speed := 3.0            ## how fast the wheels turn (radians/sec-ish)
@export var high_speed_steer_scale := 0.35 ## steering multiplier at top speed
@export var top_speed_kmh := 120.0
@export var grip := 3.0
@export var handbrake_grip := 0.9

var driver: Node = null
var _entered_frame := -1  ## ignore the key press that got us in
var _rear_wheels: Array[VehicleWheel3D] = []

@onready var camera: Camera3D = $ChaseCamera


func _ready() -> void:
	add_to_group(&"interactable")
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.3, 0)
	for child in get_children():
		if child is VehicleWheel3D:
			var w := child as VehicleWheel3D
			w.wheel_friction_slip = grip
			if w.use_as_traction:
				_rear_wheels.append(w)


# --- interactable contract ----------------------------------------------


func get_interaction_prompt() -> String:
	return "Drive"


func can_interact(_interactor: Node) -> bool:
	return driver == null


func interact(interactor: Node) -> void:
	enter(interactor)


func enter(new_driver: Node) -> void:
	driver = new_driver
	_entered_frame = Engine.get_process_frames()
	camera.make_current()
	driver_entered.emit(driver)


func exit() -> void:
	var old := driver
	driver = null
	brake = max_brake * 0.5
	engine_force = 0.0
	driver_exited.emit(old)


func get_exit_yaw() -> float:
	return global_rotation.y + PI  # car forward is +Z, the player's is -Z


## Where the driver appears when getting out: beside the driver's door.
func get_exit_position() -> Vector3:
	return global_position + global_basis.x * 2.0 + Vector3.UP * 0.2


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
	var kmh := linear_velocity.length() * 3.6
	speed_changed.emit(kmh)
	if driver == null:
		steering = move_toward(steering, 0.0, steer_speed * delta)
		return

	var throttle := Input.get_action_strength(&"move_forward") - Input.get_action_strength(&"move_back")
	var forward_speed := global_basis.z.dot(linear_velocity)  # + forward, - reversing

	# Pressing "back" while rolling forward brakes; once (nearly) stopped it reverses.
	if throttle < 0.0 and forward_speed > 1.0:
		engine_force = 0.0
		brake = max_brake * -throttle
	elif throttle > 0.0 and forward_speed < -1.0:
		engine_force = 0.0
		brake = max_brake * throttle
	else:
		brake = 0.0
		var limiter := 1.0 - clampf(absf(kmh) / top_speed_kmh, 0.0, 1.0)
		engine_force = throttle * max_engine_force * limiter

	# Note the sign: in Godot +steering turns left, so "move_left" is positive.
	var steer_input := Input.get_axis(&"move_right", &"move_left")
	var speed_factor := lerpf(1.0, high_speed_steer_scale, clampf(kmh / top_speed_kmh, 0.0, 1.0))
	var target := deg_to_rad(max_steer_deg) * steer_input * speed_factor
	steering = move_toward(steering, target, steer_speed * delta)

	var hand := Input.is_action_pressed(&"handbrake")
	for w in _rear_wheels:
		w.wheel_friction_slip = handbrake_grip if hand else grip
	if hand:
		brake = maxf(brake, max_brake * 0.3)


## Flips the car back onto its wheels (stuck on its roof).
func reset_upright() -> void:
	var yaw := global_rotation.y
	global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3.UP * 1.5)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
