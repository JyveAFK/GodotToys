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
@export var fltWalkSpeed := 5.0
@export var fltSprintSpeed := 8.5
@export var fltCrouchSpeed := 2.5
@export var fltAcceleration := 12.0      ## higher = snappier
@export var fltFriction := 14.0
@export var fltAirControl := 0.3        ## 0 = no steering in the air, 1 = full
@export_group("Jumping")
@export var fltJumpVelocity := 4.8
@export var fltCoyoteTime := 0.12       ## seconds you can still jump after walking off a ledge
@export var fltJumpBufferTime := 0.12  ## seconds a jump press is remembered before landing
@export_group("Crouch")
@export var fltStandHeight := 1.8
@export var fltCrouchHeight := 1.0
@export var fltCrouchTransitionSpeed := 10.0
@export_group("Camera")
@export var fltHeadBobAmount := 0.05
@export var fltHeadBobFrequency := 2.2
@export var fltGamepadLookSpeed := 3.0  ## radians per second at full stick
@export var fltSprintFovBoost := 8.0

## When false the player ignores input (used by the vehicle demo, cutscenes, menus).
var bolControlsEnabled := true

var _fltGravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _fltCoyoteTimer := 0.0
var _fltJumpBufferTimer := 0.0
var _bolIsCrouching := false
var _fltBobTime := 0.0
var _nodCurrentTarget: Node = null

@onready var nodHead: Node3D = $Head
@onready var nodCamera: Camera3D = $Head/Camera3D
@onready var nodInteractRay: RayCast3D = $Head/Camera3D/InteractRay
@onready var nodCollisionShape: CollisionShape3D = $CollisionShape3D
@onready var nodCeilingCheck: ShapeCast3D = $CeilingCheck
@onready var _resCapsule: CapsuleShape3D = nodCollisionShape.shape
@onready var _fltHeadBaseY: float = nodHead.position.y


func _ready() -> void:
	# Duplicate the shape so crouching doesn't resize every instance's capsule
	# (sub-resources are shared between instances of the same scene).
	_resCapsule = _resCapsule.duplicate()
	nodCollisionShape.shape = _resCapsule
	nodInteractRay.add_exception(self)
	nodCeilingCheck.add_exception(self)
	nodCamera.fov = Settings.fltCameraFov
	capture_mouse(true)


func capture_mouse(bolCaptured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if bolCaptured else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(resEvent: InputEvent) -> void:
	if not bolControlsEnabled:
		return
	if resEvent is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var resMotion := resEvent as InputEventMouseMotion
		# screen_relative ignores window stretch, so sensitivity is resolution-independent.
		_look(resMotion.screen_relative * Settings.fltMouseSensitivity * 0.01)
	elif resEvent is InputEventMouseButton and resEvent.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		capture_mouse(true)  # click the window to recapture
	elif resEvent.is_action_pressed(&"interact"):
		if _try_interact():
			# Consume the event. Otherwise the SAME key press carries on to other
			# nodes - e.g. a car we just entered would treat it as "get out".
			get_viewport().set_input_as_handled()


func _look(vc2Amount: Vector2) -> void:
	rotate_y(-vc2Amount.x)
	var fltPitchDir := 1.0 if Settings.bolInvertY else -1.0
	nodHead.rotation.x = clampf(nodHead.rotation.x + vc2Amount.y * fltPitchDir, deg_to_rad(-89), deg_to_rad(89))


func _physics_process(fltDelta: float) -> void:
	if bolControlsEnabled:
		var vc2Stick := InputSetup.get_look_vector()
		if vc2Stick != Vector2.ZERO:
			_look(vc2Stick * fltGamepadLookSpeed * fltDelta)

	_update_crouch(fltDelta)

	# --- Gravity and jumping ---
	if is_on_floor():
		_fltCoyoteTimer = fltCoyoteTime
	else:
		_fltCoyoteTimer -= fltDelta
		velocity.y -= _fltGravity * fltDelta

	_fltJumpBufferTimer -= fltDelta
	if bolControlsEnabled and Input.is_action_just_pressed(&"jump"):
		_fltJumpBufferTimer = fltJumpBufferTime
	if _fltJumpBufferTimer > 0.0 and _fltCoyoteTimer > 0.0 and not _bolIsCrouching:
		velocity.y = fltJumpVelocity
		_fltJumpBufferTimer = 0.0
		_fltCoyoteTimer = 0.0
	# Release jump early for a shorter hop (variable jump height).
	if bolControlsEnabled and Input.is_action_just_released(&"jump") and velocity.y > 0.0:
		velocity.y *= 0.5

	# --- Horizontal movement ---
	var vc2Input := Vector2.ZERO
	if bolControlsEnabled:
		vc2Input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var vc3Direction := (transform.basis * Vector3(vc2Input.x, 0, vc2Input.y)).normalized()
	var fltTargetSpeed := _get_target_speed()
	var vc3TargetVelocity := vc3Direction * fltTargetSpeed
	var vc3Horizontal := Vector3(velocity.x, 0, velocity.z)
	var fltRate := fltAcceleration if vc3Direction != Vector3.ZERO else fltFriction
	if not is_on_floor():
		fltRate *= fltAirControl
	# Frame-rate independent smoothing: same result at 30 or 240 FPS.
	vc3Horizontal = vc3Horizontal.lerp(vc3TargetVelocity, 1.0 - exp(-fltRate * fltDelta))
	velocity.x = vc3Horizontal.x
	velocity.z = vc3Horizontal.z

	move_and_slide()
	_push_rigid_bodies()
	_update_head_bob(fltDelta, vc3Horizontal.length())
	_update_interaction_target()


func _get_target_speed() -> float:
	if _bolIsCrouching:
		return fltCrouchSpeed
	if bolControlsEnabled and Input.is_action_pressed(&"sprint") and is_on_floor():
		return fltSprintSpeed
	return fltWalkSpeed


func _update_crouch(fltDelta: float) -> void:
	var bolWantsCrouch := bolControlsEnabled and Input.is_action_pressed(&"crouch")
	if bolWantsCrouch:
		_bolIsCrouching = true
	elif _bolIsCrouching:
		# Only stand up if there's room above our head.
		nodCeilingCheck.force_shapecast_update()
		if not nodCeilingCheck.is_colliding():
			_bolIsCrouching = false
	var fltTargetH := fltCrouchHeight if _bolIsCrouching else fltStandHeight
	var fltBlend := 1.0 - exp(-fltCrouchTransitionSpeed * fltDelta)
	_resCapsule.height = lerpf(_resCapsule.height, fltTargetH, fltBlend)
	nodCollisionShape.position.y = _resCapsule.height / 2.0  # keep feet on the ground
	var fltTargetHead := _fltHeadBaseY - (fltStandHeight - fltTargetH)
	nodHead.position.y = lerpf(nodHead.position.y, fltTargetHead, fltBlend)


func _update_head_bob(fltDelta: float, fltSpeed: float) -> void:
	if is_on_floor() and fltSpeed > 0.5:
		_fltBobTime += fltDelta * fltSpeed * fltHeadBobFrequency
	nodCamera.position.y = sin(_fltBobTime) * fltHeadBobAmount * clampf(fltSpeed / fltWalkSpeed, 0.0, 1.5)
	nodCamera.position.x = cos(_fltBobTime * 0.5) * fltHeadBobAmount * 0.5 * clampf(fltSpeed / fltWalkSpeed, 0.0, 1.5)
	var bolSprinting := fltSpeed > fltWalkSpeed + 0.5
	var fltTargetFov := Settings.fltCameraFov + (fltSprintFovBoost if bolSprinting else 0.0)
	nodCamera.fov = lerpf(nodCamera.fov, fltTargetFov, 1.0 - exp(-8.0 * fltDelta))


## CharacterBody3D doesn't push RigidBodies by itself; give them a nudge.
func _push_rigid_bodies() -> void:
	for intIndex in get_slide_collision_count():
		var objCol := get_slide_collision(intIndex)
		var nodBody := objCol.get_collider() as RigidBody3D
		if nodBody:
			var vc3PushDir := -objCol.get_normal()
			vc3PushDir.y = 0.0
			nodBody.apply_central_impulse(vc3PushDir * 0.6)


# --- Interaction ------------------------------------------------------------


func _update_interaction_target() -> void:
	var nodTarget: Node = null
	if bolControlsEnabled and nodInteractRay.is_colliding():
		nodTarget = _find_interactable(nodInteractRay.get_collider())
	if nodTarget != _nodCurrentTarget:
		_nodCurrentTarget = nodTarget
		interaction_prompt_changed.emit(_get_prompt(nodTarget))
	elif nodTarget and nodTarget.has_method("get_interaction_prompt"):
		# Prompts can change (door open/closed), so refresh while looking.
		interaction_prompt_changed.emit(_get_prompt(nodTarget))


## Walks up from the hit collider: the interactable might be its parent.
func _find_interactable(objNode: Object) -> Node:
	var nodNode := objNode as Node
	while nodNode:
		if nodNode.is_in_group(&"interactable"):
			if nodNode.has_method("can_interact") and not nodNode.can_interact(self):
				return null
			return nodNode
		nodNode = nodNode.get_parent()
	return null


func _get_prompt(nodTarget: Node) -> String:
	if nodTarget == null:
		return ""
	var strKey := InputSetup.event_to_text(InputSetup.get_primary_event(&"interact"))
	var strText: String = nodTarget.get_interaction_prompt() if nodTarget.has_method("get_interaction_prompt") else "Interact"
	return "[%s] %s" % [strKey, strText]


func _try_interact() -> bool:
	if _nodCurrentTarget and _nodCurrentTarget.has_method("interact"):
		_nodCurrentTarget.interact(self)
		return true
	return false


## Teleport helper (spawn points, leaving vehicles).
func teleport(vc3To: Vector3, fltYaw := 0.0) -> void:
	global_position = vc3To
	rotation.y = fltYaw
	velocity = Vector3.ZERO
