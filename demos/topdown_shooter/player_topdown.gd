class_name PlayerTopDown
extends CharacterBody2D
## Twin-stick style top-down player: 8-way movement with acceleration, aim at
## the mouse (or right stick), shoot pooled bullets, dash with a cooldown and
## brief invulnerability.

signal died

@export var speed := 320.0
@export var acceleration := 2400.0
@export var dash_speed := 1100.0
@export var dash_time := 0.14
@export var dash_cooldown := 0.6
@export var fire_rate := 9.0  ## shots per second

var bullet_pool: ObjectPool
var camera: ShakeCamera2D
var health := HealthComponent.new()

var _dash_left := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector2.ZERO
var _fire_cd := 0.0
var _aim := Vector2.RIGHT
var _visual: Node2D
var _hurtbox := Hurtbox2D.new()


func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING  # no floor/gravity in top-down
	var shape := CircleShape2D.new()
	shape.radius = 16
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)

	_visual = Node2D.new()
	_visual.add_child(LevelBuilder.make_circle_polygon(16, Color(0.3, 0.7, 1.0)))
	var gun := LevelBuilder.make_rect_polygon(Vector2(18, 8), Color(0.85, 0.9, 1.0))
	gun.position = Vector2(18, 0)
	_visual.add_child(gun)
	add_child(_visual)

	health.max_health = 100.0
	health.invulnerability_time = 0.6
	add_child(health)
	health.died.connect(died.emit)
	health.damaged.connect(func(_a: float, _s: Node) -> void:
		camera.add_trauma(0.45)
		modulate = Color(1, 0.4, 0.4)
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.3))

	# Hurtbox listens for enemy hitboxes (enemies put their contact hitbox on ENEMY).
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = Layers.ENEMY
	_hurtbox.health = health
	var hshape := CollisionShape2D.new()
	hshape.shape = shape
	_hurtbox.add_child(hshape)
	add_child(_hurtbox)

	camera = ShakeCamera2D.new()
	camera.position_smoothing_enabled = true
	add_child(camera)


func _physics_process(delta: float) -> void:
	_dash_cd -= delta
	_fire_cd -= delta

	# Aim: right stick if used, otherwise the mouse.
	var stick := InputSetup.get_look_vector()
	if stick.length() > 0.3:
		_aim = stick.normalized()
	else:
		var to_mouse := get_global_mouse_position() - global_position
		if to_mouse.length_squared() > 4.0:
			_aim = to_mouse.normalized()
	_visual.rotation = _aim.angle()

	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if _dash_left > 0.0:
		_dash_left -= delta
		velocity = _dash_dir * dash_speed
	else:
		velocity = velocity.move_toward(input * speed, acceleration * delta)
		if Input.is_action_just_pressed(&"dash") and _dash_cd <= 0.0:
			_dash_dir = input if input != Vector2.ZERO else _aim
			_dash_left = dash_time
			_dash_cd = dash_cooldown
			# Brief invulnerability while dashing (classic "i-frames").
			_hurtbox.set_deferred(&"monitoring", false)
			get_tree().create_timer(dash_time + 0.05).timeout.connect(
				func() -> void: _hurtbox.monitoring = true)
	move_and_slide()

	if Input.is_action_pressed(&"attack") and _fire_cd <= 0.0 and bullet_pool:
		_fire_cd = 1.0 / fire_rate
		var b := bullet_pool.acquire() as Bullet
		if b:
			var spread := randf_range(-0.04, 0.04)
			b.fire(global_position + _aim * 28.0, _aim.rotated(spread))
			camera.add_trauma(0.05)
			AudioManager.play_sfx(AudioManager.beep(520.0, 0.04, 0.2), -6.0, 0.15)
