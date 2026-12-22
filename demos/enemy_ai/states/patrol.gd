extends State
## Walk between patrol points, pausing at each. Switch to Chase on sight.

@export var wait_time := 1.5

var _index := 0
var _wait := 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	var e := actor as Enemy3D
	_wait = 0.0
	if not e.patrol_points.is_empty():
		e.agent.target_position = e.patrol_points[_index]


func physics_update(delta: float) -> void:
	var e := actor as Enemy3D
	if e.can_see_target():
		finished.emit(&"Chase", {})
		return
	if e.patrol_points.is_empty():
		e.stand(delta)
		return
	if e.agent.is_navigation_finished():
		e.stand(delta)
		_wait += delta
		if _wait >= wait_time:
			_wait = 0.0
			_index = (_index + 1) % e.patrol_points.size()
			e.agent.target_position = e.patrol_points[_index]
	else:
		e.move_along_path(e.walk_speed, delta)
