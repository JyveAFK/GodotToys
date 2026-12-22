extends State
## Run at the target. While it's visible, re-path a few times per second
## (re-pathing every frame is wasteful). If it hides, go to where it was last
## seen and give up after `give_up_time`.

@export var repath_interval := 0.25
@export var give_up_time := 4.0

var _repath := 0.0
var _unseen := 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	var e := actor as Enemy3D
	_repath = 0.0
	_unseen = 0.0
	e.agent.target_position = e.last_known_target_position


func physics_update(delta: float) -> void:
	var e := actor as Enemy3D
	if e.can_see_target():
		_unseen = 0.0
		if e.distance_to_target() <= e.attack_range:
			finished.emit(&"Attack", {})
			return
		_repath -= delta
		if _repath <= 0.0:
			_repath = repath_interval
			e.agent.target_position = e.target.global_position
	else:
		_unseen += delta
		e.agent.target_position = e.last_known_target_position
		if _unseen > give_up_time or (e.agent.is_navigation_finished() and _unseen > 1.0):
			finished.emit(&"Patrol", {})
			return
	e.move_along_path(e.run_speed, delta)
