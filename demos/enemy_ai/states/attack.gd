extends State
## Stand, face the target and hit it on a cooldown. A short wind-up makes
## attacks readable (and dodgeable) - the model leans back, then lunges.

var _cooldown := 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	_cooldown = 0.35  # wind-up before the first hit


func physics_update(delta: float) -> void:
	var e := actor as Enemy3D
	if not is_instance_valid(e.target):
		finished.emit(&"Patrol", {})
		return
	e.stand(delta)
	e.face(e.target.global_position, delta)
	if e.distance_to_target() > e.attack_range * 1.25:
		finished.emit(&"Chase", {})
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = e.attack_cooldown
		_hit(e)


func _hit(e: Enemy3D) -> void:
	var t := e.create_tween()
	t.tween_property(e.model, "position:z", -0.4, 0.08)
	t.tween_property(e.model, "position:z", 0.0, 0.15)
	var hp := HealthComponent.find_in(e.target)
	if hp:
		hp.damage(e.attack_damage, e)
