class_name PlayerTopDown
extends CharacterBody2D
## Twin-stick style top-down player: 8-way movement with acceleration, aim at
## the mouse (or right stick), shoot pooled bullets, dash with a cooldown and
## brief invulnerability.

signal died

@export var fltSpeed := 320.0
@export var fltAcceleration := 2400.0
@export var fltDashSpeed := 1100.0
@export var fltDashTime := 0.14
@export var fltDashCooldown := 0.6
@export var fltFireRate := 9.0  ## shots per second

var nodBulletPool: ObjectPool
var nodCamera: ShakeCamera2D
var nodHealth := HealthComponent.new()

var _fltDashLeft := 0.0
var _fltDashCd := 0.0
var _vc2DashDir := Vector2.ZERO
var _fltFireCd := 0.0
var _vc2Aim := Vector2.RIGHT
var _nodVisual: Node2D
var _nodHurtbox := Hurtbox2D.new()


func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING  # no floor/gravity in top-down
	var resShape := CircleShape2D.new()
	resShape.radius = 16
	var nodCollisionShape2D := CollisionShape2D.new()
	nodCollisionShape2D.shape = resShape
	add_child(nodCollisionShape2D)

	_nodVisual = Node2D.new()
	_nodVisual.add_child(LevelBuilder.make_circle_polygon(16, Color(0.3, 0.7, 1.0)))
	var nodGun := LevelBuilder.make_rect_polygon(Vector2(18, 8), Color(0.85, 0.9, 1.0))
	nodGun.position = Vector2(18, 0)
	_nodVisual.add_child(nodGun)
	add_child(_nodVisual)

	nodHealth.fltMaxHealth = 100.0
	nodHealth.fltInvulnerabilityTime = 0.6
	add_child(nodHealth)
	nodHealth.died.connect(died.emit)
	nodHealth.damaged.connect(func(_fltAmount: float, _nodNode: Node) -> void:
		nodCamera.add_trauma(0.45)
		modulate = Color(1, 0.4, 0.4)
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.3))

	# Hurtbox listens for enemy hitboxes (enemies put their contact hitbox on ENEMY).
	_nodHurtbox.collision_layer = 0
	_nodHurtbox.collision_mask = Layers.ENEMY
	_nodHurtbox.nodHealth = nodHealth
	var nodHshape := CollisionShape2D.new()
	nodHshape.shape = resShape
	_nodHurtbox.add_child(nodHshape)
	add_child(_nodHurtbox)

	nodCamera = ShakeCamera2D.new()
	nodCamera.position_smoothing_enabled = true
	add_child(nodCamera)


func _physics_process(fltDelta: float) -> void:
	_fltDashCd -= fltDelta
	_fltFireCd -= fltDelta

	# Aim: right stick if used, otherwise the mouse.
	var vc2Stick := InputSetup.get_look_vector()
	if vc2Stick.length() > 0.3:
		_vc2Aim = vc2Stick.normalized()
	else:
		var vc2ToMouse := get_global_mouse_position() - global_position
		if vc2ToMouse.length_squared() > 4.0:
			_vc2Aim = vc2ToMouse.normalized()
	_nodVisual.rotation = _vc2Aim.angle()

	var vc2Input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if _fltDashLeft > 0.0:
		_fltDashLeft -= fltDelta
		velocity = _vc2DashDir * fltDashSpeed
	else:
		velocity = velocity.move_toward(vc2Input * fltSpeed, fltAcceleration * fltDelta)
		if Input.is_action_just_pressed(&"dash") and _fltDashCd <= 0.0:
			_vc2DashDir = vc2Input if vc2Input != Vector2.ZERO else _vc2Aim
			_fltDashLeft = fltDashTime
			_fltDashCd = fltDashCooldown
			# Brief invulnerability while dashing (classic "i-frames").
			_nodHurtbox.set_deferred(&"monitoring", false)
			get_tree().create_timer(fltDashTime + 0.05).timeout.connect(
				func() -> void: _nodHurtbox.monitoring = true)
	move_and_slide()

	if Input.is_action_pressed(&"attack") and _fltFireCd <= 0.0 and nodBulletPool:
		_fltFireCd = 1.0 / fltFireRate
		var nodBullet := nodBulletPool.acquire() as Bullet
		if nodBullet:
			var fltSpread := randf_range(-0.04, 0.04)
			nodBullet.fire(global_position + _vc2Aim * 28.0, _vc2Aim.rotated(fltSpread))
			nodCamera.add_trauma(0.05)
			AudioManager.play_sfx(AudioManager.beep(520.0, 0.04, 0.2), -6.0, 0.15)
