extends State
## Stand, face the target and hit it on a cooldown. A short wind-up makes
## attacks readable (and dodgeable) - the model leans back, then lunges.

var _fltCooldown := 0.0


func enter(_strPrevious: StringName, _dicData: Dictionary) -> void:
	_fltCooldown = 0.35  # wind-up before the first hit


func physics_update(fltDelta: float) -> void:
	var nodEnemy3D := nodActor as Enemy3D
	if not is_instance_valid(nodEnemy3D.nodTarget):
		finished.emit(&"Patrol", {})
		return
	nodEnemy3D.stand(fltDelta)
	nodEnemy3D.face(nodEnemy3D.nodTarget.global_position, fltDelta)
	if nodEnemy3D.distance_to_target() > nodEnemy3D.fltAttackRange * 1.25:
		finished.emit(&"Chase", {})
		return
	_fltCooldown -= fltDelta
	if _fltCooldown <= 0.0:
		_fltCooldown = nodEnemy3D.fltAttackCooldown
		_hit(nodEnemy3D)


func _hit(nodEnemy3D: Enemy3D) -> void:
	var objTween := nodEnemy3D.create_tween()
	objTween.tween_property(nodEnemy3D.nodModel, "position:z", -0.4, 0.08)
	objTween.tween_property(nodEnemy3D.nodModel, "position:z", 0.0, 0.15)
	var nodHp := HealthComponent.find_in(nodEnemy3D.nodTarget)
	if nodHp:
		nodHp.damage(nodEnemy3D.fltAttackDamage, nodEnemy3D)
