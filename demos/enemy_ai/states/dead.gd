extends State
## Topple over, stop colliding, report the kill, then remove the body.

@export var fltCorpseTime := 4.0


func enter(_strPrevious: StringName, _dicData: Dictionary) -> void:
	var nodEnemy3D := nodActor as Enemy3D
	# Disabling the shape must be deferred when this happens during physics.
	nodEnemy3D.get_node("CollisionShape3D").set_deferred(&"disabled", true)
	nodEnemy3D.velocity = Vector3.ZERO
	var objTween := nodEnemy3D.create_tween()
	objTween.tween_property(nodEnemy3D.nodModel, "rotation:x", -PI / 2.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	objTween.parallel().tween_property(nodEnemy3D.nodModel, "position:y", 0.4, 0.4)
	objTween.tween_interval(fltCorpseTime)
	objTween.tween_callback(nodEnemy3D.queue_free)
	EventBus.enemy_killed.emit(&"guard")


func physics_update(_fltDelta: float) -> void:
	pass  # the dead don't move
