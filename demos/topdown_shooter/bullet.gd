class_name Bullet
extends Hitbox2D
## Pooled projectile. A Hitbox2D that also moves and dies on walls.
##
## Lifecycle with ObjectPool:
##   pool.acquire() -> fire(pos, dir) -> flies -> hits something or times out
##   -> _despawn() -> pool.release(self) -> invisible + disabled until reused.

@export var speed := 900.0
@export var lifetime := 1.2

var _direction := Vector2.RIGHT
var _time_left := 0.0


func _ready() -> void:
	super()
	one_shot = true
	body_entered.connect(func(_b: Node2D) -> void: _despawn())  # walls
	hit.connect(func(_h: Hurtbox2D) -> void: _despawn.call_deferred())


func fire(from: Vector2, direction: Vector2) -> void:
	global_position = from
	_direction = direction.normalized()
	rotation = _direction.angle()
	_time_left = lifetime


func on_acquire() -> void:
	set_deferred(&"monitorable", true)
	set_deferred(&"monitoring", true)  # needed to detect walls (body_entered)


func on_release() -> void:
	set_deferred(&"monitorable", false)
	set_deferred(&"monitoring", false)


func _physics_process(delta: float) -> void:
	global_position += _direction * speed * delta
	_time_left -= delta
	if _time_left <= 0.0:
		_despawn()


func _despawn() -> void:
	# Untyped on purpose: the pool may already be freed (scene change), and
	# assigning a freed object to a typed variable is an error.
	var pool: Variant = get_meta(&"pool", null)
	if is_instance_valid(pool):
		(pool as ObjectPool).release(self)
	else:
		queue_free()
