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

@export var run_speed := 260.0
@export var acceleration := 2200.0
@export var friction := 2600.0
@export var air_acceleration := 1400.0
@export var jump_velocity := -520.0
@export var rise_gravity := 1300.0
@export var fall_gravity := 2100.0
@export var max_fall_speed := 900.0
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12
@export var jump_cut := 0.45           ## velocity multiplier when jump is released early
@export var wall_slide_speed := 120.0
@export var wall_jump_push := 320.0

var _coyote := 0.0
var _buffer := 0.0
var _was_on_floor := false
var _visual: Node2D
var _facing := 1.0


func _ready() -> void:
	_build()


func _build() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.PICKUP
	var shape := RectangleShape2D.new()
	shape.size = Vector2(28, 44)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	_visual = Node2D.new()
	_visual.name = "Visual"
	var body := LevelBuilder.make_rect_polygon(Vector2(28, 44), Color(0.95, 0.55, 0.25))
	var eye := LevelBuilder.make_rect_polygon(Vector2(6, 6), Color.WHITE)
	eye.position = Vector2(7, -10)
	_visual.add_child(body)
	_visual.add_child(eye)
	add_child(_visual)
	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	cam.drag_horizontal_enabled = true
	cam.limit_left = -200
	cam.limit_bottom = 800
	add_child(cam)


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()
	var axis := Input.get_axis(&"move_left", &"move_right")

	# --- timers ---
	_coyote = coyote_time if on_floor else _coyote - delta
	_buffer = jump_buffer_time if Input.is_action_just_pressed(&"jump") else _buffer - delta

	# --- gravity (stronger when falling) ---
	var g := rise_gravity if velocity.y < 0.0 else fall_gravity
	velocity.y = minf(velocity.y + g * delta, max_fall_speed)

	# --- wall slide ---
	var on_wall := is_on_wall_only() and axis != 0.0
	if on_wall and velocity.y > wall_slide_speed:
		velocity.y = wall_slide_speed

	# --- jumping ---
	if _buffer > 0.0:
		if _coyote > 0.0:
			velocity.y = jump_velocity
			_buffer = 0.0
			_coyote = 0.0
			_squash(Vector2(0.7, 1.3))
		elif on_wall:
			var normal := get_wall_normal()
			velocity = Vector2(normal.x * wall_jump_push, jump_velocity * 0.9)
			_buffer = 0.0
			_squash(Vector2(0.7, 1.3))
	if Input.is_action_just_released(&"jump") and velocity.y < 0.0:
		velocity.y *= jump_cut

	# --- horizontal ---
	var accel := acceleration if on_floor else air_acceleration
	if axis != 0.0:
		velocity.x = move_toward(velocity.x, axis * run_speed, accel * delta)
		_facing = signf(axis)
	else:
		velocity.x = move_toward(velocity.x, 0.0, (friction if on_floor else air_acceleration * 0.5) * delta)

	move_and_slide()

	# Landing squash.
	if is_on_floor() and not _was_on_floor:
		_squash(Vector2(1.3, 0.75))
	_was_on_floor = is_on_floor()
	_visual.scale.x = absf(_visual.scale.x) * _facing

	# Fell off the world: respawn.
	if global_position.y > 1200.0:
		global_position = Vector2(80, 300)
		velocity = Vector2.ZERO


func _squash(amount: Vector2) -> void:
	_visual.scale = Vector2(amount.x * _facing, amount.y)
	var t := create_tween()
	t.tween_property(_visual, "scale", Vector2(_facing, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
