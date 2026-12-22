class_name PlayerPlatformer
extends CharacterBody2D
## 2D platformer character with the "game feel" tricks players expect:
##   * coyote time        - jump shortly after running off a ledge
##   * jump buffering     - press jump just before landing and it still counts
##   * variable height    - release jump early for a short hop
##   * separate rise/fall gravity - snappy, less floaty arcs
##   * wall slide + wall jump
##   * squash & stretch on jump/land (purely visual, on the Visual node)
##
## Built in code (no .tscn) to show the node setup explicitly - see _build().

@export var fltRunSpeed := 260.0
@export var fltAcceleration := 2200.0
@export var fltFriction := 2600.0
@export var fltAirAcceleration := 1400.0
@export var fltJumpVelocity := -520.0
@export var fltRiseGravity := 1300.0
@export var fltFallGravity := 2100.0
@export var fltMaxFallSpeed := 900.0
@export var fltCoyoteTime := 0.1
@export var fltJumpBufferTime := 0.12
@export var fltJumpCut := 0.45           ## velocity multiplier when jump is released early
@export var fltWallSlideSpeed := 120.0
@export var fltWallJumpPush := 320.0

var _fltCoyote := 0.0
var _fltBuffer := 0.0
var _bolWasOnFloor := false
var _nodVisual: Node2D
var _fltFacing := 1.0


func _ready() -> void:
	_build()


func _build() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.PICKUP
	var resShape := RectangleShape2D.new()
	resShape.size = Vector2(28, 44)
	var nodCollisionShape2D := CollisionShape2D.new()
	nodCollisionShape2D.shape = resShape
	add_child(nodCollisionShape2D)
	_nodVisual = Node2D.new()
	_nodVisual.name = "Visual"
	var nodBody := LevelBuilder.make_rect_polygon(Vector2(28, 44), Color(0.95, 0.55, 0.25))
	var nodEye := LevelBuilder.make_rect_polygon(Vector2(6, 6), Color.WHITE)
	nodEye.position = Vector2(7, -10)
	_nodVisual.add_child(nodBody)
	_nodVisual.add_child(nodEye)
	add_child(_nodVisual)
	var nodCam := Camera2D.new()
	nodCam.position_smoothing_enabled = true
	nodCam.position_smoothing_speed = 6.0
	nodCam.drag_horizontal_enabled = true
	nodCam.limit_left = -200
	nodCam.limit_bottom = 800
	add_child(nodCam)


func _physics_process(fltDelta: float) -> void:
	var bolOnFloor := is_on_floor()
	var fltAxis := Input.get_axis(&"move_left", &"move_right")

	# --- timers ---
	_fltCoyote = fltCoyoteTime if bolOnFloor else _fltCoyote - fltDelta
	_fltBuffer = fltJumpBufferTime if Input.is_action_just_pressed(&"jump") else _fltBuffer - fltDelta

	# --- gravity (stronger when falling) ---
	var fltGravity := fltRiseGravity if velocity.y < 0.0 else fltFallGravity
	velocity.y = minf(velocity.y + fltGravity * fltDelta, fltMaxFallSpeed)

	# --- wall slide ---
	var bolOnWall := is_on_wall_only() and fltAxis != 0.0
	if bolOnWall and velocity.y > fltWallSlideSpeed:
		velocity.y = fltWallSlideSpeed

	# --- jumping ---
	if _fltBuffer > 0.0:
		if _fltCoyote > 0.0:
			velocity.y = fltJumpVelocity
			_fltBuffer = 0.0
			_fltCoyote = 0.0
			_squash(Vector2(0.7, 1.3))
		elif bolOnWall:
			var vc2Normal := get_wall_normal()
			velocity = Vector2(vc2Normal.x * fltWallJumpPush, fltJumpVelocity * 0.9)
			_fltBuffer = 0.0
			_squash(Vector2(0.7, 1.3))
	if Input.is_action_just_released(&"jump") and velocity.y < 0.0:
		velocity.y *= fltJumpCut

	# --- horizontal ---
	var fltAccel := fltAcceleration if bolOnFloor else fltAirAcceleration
	if fltAxis != 0.0:
		velocity.x = move_toward(velocity.x, fltAxis * fltRunSpeed, fltAccel * fltDelta)
		_fltFacing = signf(fltAxis)
	else:
		velocity.x = move_toward(velocity.x, 0.0, (fltFriction if bolOnFloor else fltAirAcceleration * 0.5) * fltDelta)

	move_and_slide()

	# Landing squash.
	if is_on_floor() and not _bolWasOnFloor:
		_squash(Vector2(1.3, 0.75))
	_bolWasOnFloor = is_on_floor()
	_nodVisual.scale.x = absf(_nodVisual.scale.x) * _fltFacing

	# Fell off the world: respawn.
	if global_position.y > 1200.0:
		global_position = Vector2(80, 300)
		velocity = Vector2.ZERO


func _squash(vc2Amount: Vector2) -> void:
	_nodVisual.scale = Vector2(vc2Amount.x * _fltFacing, vc2Amount.y)
	var objTween := create_tween()
	objTween.tween_property(_nodVisual, "scale", Vector2(_fltFacing, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
