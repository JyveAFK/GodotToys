class_name PlayerFPS
extends CharacterBody3D
## First-person character controller.
##
## Features: mouse + right-stick look, acceleration/friction, sprint, crouch
## (with a ceiling check so you can't stand up inside a vent), coyote time,
## jump buffering, air control, head bob, FOV kick when sprinting, and an
## interaction raycast that works with anything in the "interactable" group.
##
## The interaction contract (duck typing - no base class needed):
##     func interact(interactor: Node) -> void
##     func get_interaction_prompt() -> String      (optional)
##     func can_interact(interactor: Node) -> bool   (optional)
##
## Scene layout (player_fps.tscn):
##   PlayerFPS (CharacterBody3D)
##   ├─ CollisionShape3D  (capsule)
##   ├─ CeilingCheck      (ShapeCast3D, used when un-crouching)
##   └─ Head (Node3D)     (rotates on X for pitch; body rotates on Y for yaw)
##      └─ Camera3D
##         └─ InteractRay (RayCast3D)

signal interaction_prompt_changed(text: String)  ## "" when nothing is targeted

@export_group("Movement")
@export var walk_speed := 5.0
@export var sprint_speed := 8.5
@export var crouch_speed := 2.5
@export var acceleration := 12.0      ## higher = snappier
@export var friction := 14.0
@export var air_control := 0.3        ## 0 = no steering in the air, 1 = full
@export_group("Jumping")
@export var jump_velocity := 4.8
@export var coyote_time := 0.12       ## seconds you can still jump after walking off a ledge
@export var jump_buffer_time := 0.12  ## seconds a jump press is remembered before landing
@export_group("Crouch")
@export var stand_height := 1.8
@export var crouch_height := 1.0
@export var crouch_transition_speed := 10.0
@export_group("Camera")
@export var head_bob_amount := 0.05
@export var head_bob_frequency := 2.2
@export var gamepad_look_speed := 3.0  ## radians per second at full stick
@export var sprint_fov_boost := 8.0

## When false the player ignores input (used by the vehicle demo, cutscenes, menus).
var controls_enabled := true

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _is_crouching := false
var _bob_time := 0.0
var _current_target: Node = null

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var ceiling_check: ShapeCast3D = $CeilingCheck
@onready var _capsule: CapsuleShape3D = collision_shape.shape
@onready var _head_base_y: float = head.position.y


func _ready() -> void:
	# Duplicate the shape so crouching doesn't resize every instance's capsule
	# (sub-resources are shared between instances of the same scene).
	_capsule = _capsule.duplicate()
	collision_shape.shape = _capsule
	interact_ray.add_exception(self)
	ceiling_check.add_exception(self)
	camera.fov = Settings.camera_fov
	capture_mouse(true)


func capture_mouse(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		# screen_relative ignores window stretch, so sensitivity is resolution-independent.
		_look(motion.screen_relative * Settings.mouse_sensitivity * 0.01)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		capture_mouse(true)  # click the window to recapture
	elif event.is_action_pressed(&"interact"):
		if _try_interact():
			# Consume the event. Otherwise the SAME key press carries on to other
			# nodes - e.g. a car we just entered would treat it as "get out".
			get_viewport().set_input_as_handled()


func _look(amount: Vector2) -> void:
	rotate_y(-amount.x)
	var pitch_dir := 1.0 if Settings.invert_y else -1.0
	head.rotation.x = clampf(head.rotation.x + amount.y * pitch_dir, deg_to_rad(-89), deg_to_rad(89))


func _physics_process(delta: float) -> void:
	if controls_enabled:
		var stick := InputSetup.get_look_vector()
		if stick != Vector2.ZERO:
			_look(stick * gamepad_look_speed * delta)

	_update_crouch(delta)

	# --- Gravity and jumping ---
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer -= delta
		velocity.y -= _gravity * delta

	_jump_buffer_timer -= delta
	if controls_enabled and Input.is_action_just_pressed(&"jump"):
		_jump_buffer_timer = jump_buffer_time
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not _is_crouching:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
	# Release jump early for a shorter hop (variable jump height).
	if controls_enabled and Input.is_action_just_released(&"jump") and velocity.y > 0.0:
		velocity.y *= 0.5

	# --- Horizontal movement ---
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var target_speed := _get_target_speed()
	var target_velocity := direction * target_speed
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var rate := acceleration if direction != Vector3.ZERO else friction
	if not is_on_floor():
		rate *= air_control
	# Frame-rate independent smoothing: same result at 30 or 240 FPS.
	horizontal = horizontal.lerp(target_velocity, 1.0 - exp(-rate * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()
	_push_rigid_bodies()
	_update_head_bob(delta, horizontal.length())
	_update_interaction_target()


func _get_target_speed() -> float:
	if _is_crouching:
		return crouch_speed
	if controls_enabled and Input.is_action_pressed(&"sprint") and is_on_floor():
		return sprint_speed
	return walk_speed


func _update_crouch(delta: float) -> void:
	var wants_crouch := controls_enabled and Input.is_action_pressed(&"crouch")
	if wants_crouch:
		_is_crouching = true
	elif _is_crouching:
		# Only stand up if there's room above our head.
		ceiling_check.force_shapecast_update()
		if not ceiling_check.is_colliding():
			_is_crouching = false
	var target_h := crouch_height if _is_crouching else stand_height
	var t := 1.0 - exp(-crouch_transition_speed * delta)
	_capsule.height = lerpf(_capsule.height, target_h, t)
	collision_shape.position.y = _capsule.height / 2.0  # keep feet on the ground
	var target_head := _head_base_y - (stand_height - target_h)
	head.position.y = lerpf(head.position.y, target_head, t)


func _update_head_bob(delta: float, speed: float) -> void:
	if is_on_floor() and speed > 0.5:
		_bob_time += delta * speed * head_bob_frequency
	camera.position.y = sin(_bob_time) * head_bob_amount * clampf(speed / walk_speed, 0.0, 1.5)
	camera.position.x = cos(_bob_time * 0.5) * head_bob_amount * 0.5 * clampf(speed / walk_speed, 0.0, 1.5)
	var sprinting := speed > walk_speed + 0.5
	var target_fov := Settings.camera_fov + (sprint_fov_boost if sprinting else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-8.0 * delta))


## CharacterBody3D doesn't push RigidBodies by itself; give them a nudge.
func _push_rigid_bodies() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider() as RigidBody3D
		if body:
			var push_dir := -col.get_normal()
			push_dir.y = 0.0
			body.apply_central_impulse(push_dir * 0.6)


# --- Interaction ------------------------------------------------------------


func _update_interaction_target() -> void:
	var target: Node = null
	if controls_enabled and interact_ray.is_colliding():
		target = _find_interactable(interact_ray.get_collider())
	if target != _current_target:
		_current_target = target
		interaction_prompt_changed.emit(_get_prompt(target))
	elif target and target.has_method("get_interaction_prompt"):
		# Prompts can change (door open/closed), so refresh while looking.
		interaction_prompt_changed.emit(_get_prompt(target))


## Walks up from the hit collider: the interactable might be its parent.
func _find_interactable(node: Object) -> Node:
	var n := node as Node
	while n:
		if n.is_in_group(&"interactable"):
			if n.has_method("can_interact") and not n.can_interact(self):
				return null
			return n
		n = n.get_parent()
	return null


func _get_prompt(target: Node) -> String:
	if target == null:
		return ""
	var key := InputSetup.event_to_text(InputSetup.get_primary_event(&"interact"))
	var text: String = target.get_interaction_prompt() if target.has_method("get_interaction_prompt") else "Interact"
	return "[%s] %s" % [key, text]


func _try_interact() -> bool:
	if _current_target and _current_target.has_method("interact"):
		_current_target.interact(self)
		return true
	return false


## Teleport helper (spawn points, leaving vehicles).
func teleport(to: Vector3, yaw := 0.0) -> void:
	global_position = to
	rotation.y = yaw
	velocity = Vector3.ZERO
