extends State
## Walk between patrol points, pausing at each. Switch to Chase on sight.

@export var fltWaitTime := 1.5

var _intIndex := 0
var _fltWait := 0.0


func enter(_strPrevious: StringName, _dicData: Dictionary) -> void:
	var nodEnemy3D := nodActor as Enemy3D
	_fltWait = 0.0
	if not nodEnemy3D.vc3PatrolPointArray.is_empty():
		nodEnemy3D.nodAgent.target_position = nodEnemy3D.vc3PatrolPointArray[_intIndex]


func physics_update(fltDelta: float) -> void:
	var nodEnemy3D := nodActor as Enemy3D
	if nodEnemy3D.can_see_target():
		finished.emit(&"Chase", {})
		return
	if nodEnemy3D.vc3PatrolPointArray.is_empty():
		nodEnemy3D.stand(fltDelta)
		return
	if nodEnemy3D.nodAgent.is_navigation_finished():
		nodEnemy3D.stand(fltDelta)
		_fltWait += fltDelta
		if _fltWait >= fltWaitTime:
			_fltWait = 0.0
			_intIndex = (_intIndex + 1) % nodEnemy3D.vc3PatrolPointArray.size()
			nodEnemy3D.nodAgent.target_position = nodEnemy3D.vc3PatrolPointArray[_intIndex]
	else:
		nodEnemy3D.move_along_path(nodEnemy3D.fltWalkSpeed, fltDelta)
