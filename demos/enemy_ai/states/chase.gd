extends State
## Run at the target. While it's visible, re-path a few times per second
## (re-pathing every frame is wasteful). If it hides, go to where it was last
## seen and give up after `fltGiveUpTime`.

@export var fltRepathInterval := 0.25
@export var fltGiveUpTime := 4.0

var _fltRepath := 0.0
var _fltUnseen := 0.0


func enter(_strPrevious: StringName, _dicData: Dictionary) -> void:
	var nodEnemy3D := nodActor as Enemy3D
	_fltRepath = 0.0
	_fltUnseen = 0.0
	nodEnemy3D.nodAgent.target_position = nodEnemy3D.vc3LastKnownTargetPosition


func physics_update(fltDelta: float) -> void:
	var nodEnemy3D := nodActor as Enemy3D
	if nodEnemy3D.can_see_target():
		_fltUnseen = 0.0
		if nodEnemy3D.distance_to_target() <= nodEnemy3D.fltAttackRange:
			finished.emit(&"Attack", {})
			return
		_fltRepath -= fltDelta
		if _fltRepath <= 0.0:
			_fltRepath = fltRepathInterval
			nodEnemy3D.nodAgent.target_position = nodEnemy3D.nodTarget.global_position
	else:
		_fltUnseen += fltDelta
		nodEnemy3D.nodAgent.target_position = nodEnemy3D.vc3LastKnownTargetPosition
		if _fltUnseen > fltGiveUpTime or (nodEnemy3D.nodAgent.is_navigation_finished() and _fltUnseen > 1.0):
			finished.emit(&"Patrol", {})
			return
	nodEnemy3D.move_along_path(nodEnemy3D.fltRunSpeed, fltDelta)
