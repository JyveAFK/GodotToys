class_name Bullet
extends Hitbox2D
## Pooled projectile. A Hitbox2D that also moves and dies on walls.
##
## Lifecycle with ObjectPool:
##   nodPool.acquire() -> fire(vc2From, vc2Direction) -> flies -> hits something or times out
##   -> _despawn() -> nodPool.release(self) -> invisible + disabled until reused.

@export var fltSpeed := 900.0
@export var fltLifetime := 1.2

var _vc2Direction := Vector2.RIGHT
var _fltTimeLeft := 0.0


func _ready() -> void:
	super()
	bolOneShot = true
	body_entered.connect(func(_nodNode2D: Node2D) -> void: _despawn())  # walls
	hit.connect(func(_nodHurtbox2D: Hurtbox2D) -> void: _despawn.call_deferred())


func fire(vc2From: Vector2, vc2Direction: Vector2) -> void:
	global_position = vc2From
	_vc2Direction = vc2Direction.normalized()
	rotation = _vc2Direction.angle()
	_fltTimeLeft = fltLifetime


func on_acquire() -> void:
	set_deferred(&"monitorable", true)
	set_deferred(&"monitoring", true)  # needed to detect walls (body_entered)


func on_release() -> void:
	set_deferred(&"monitorable", false)
	set_deferred(&"monitoring", false)


func _physics_process(fltDelta: float) -> void:
	global_position += _vc2Direction * fltSpeed * fltDelta
	_fltTimeLeft -= fltDelta
	if _fltTimeLeft <= 0.0:
		_despawn()


func _despawn() -> void:
	# Untyped on purpose: the pool may already be freed (scene change), and
	# assigning a freed object to a typed variable is an error.
	var objPool: Variant = get_meta(&"pool", null)
	if is_instance_valid(objPool):
		(objPool as ObjectPool).release(self)
	else:
		queue_free()
