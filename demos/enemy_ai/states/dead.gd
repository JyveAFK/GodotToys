extends State
## Topple over, stop colliding, report the kill, then remove the body.

@export var corpse_time := 4.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	var e := actor as Enemy3D
	# Disabling the shape must be deferred when this happens during physics.
	e.get_node("CollisionShape3D").set_deferred(&"disabled", true)
	e.velocity = Vector3.ZERO
	var t := e.create_tween()
	t.tween_property(e.model, "rotation:x", -PI / 2.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(e.model, "position:y", 0.4, 0.4)
	t.tween_interval(corpse_time)
	t.tween_callback(e.queue_free)
	EventBus.enemy_killed.emit(&"guard")


func physics_update(_delta: float) -> void:
	pass  # the dead don't move
