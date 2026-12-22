extends Node3D
## Pause demo. Press Esc. Watch which things keep moving:
##   red cubes   - PROCESS_MODE_PAUSABLE (default): stop when paused
##   green cube  - PROCESS_MODE_ALWAYS: keeps spinning
##   blue cube   - PROCESS_MODE_WHEN_PAUSED: only spins while paused
##   rigid boxes - physics stops too
## The pause menu itself is ui/pause_menu.tscn (PROCESS_MODE_ALWAYS).

var _nodClock := Label.new()
var _fltElapsed := 0.0


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(30, 30))
	var nodCam := Camera3D.new()
	nodCam.position = Vector3(0, 5, 10)
	add_child(nodCam)
	nodCam.look_at(Vector3(0, 1, 0))
	for intIndex in 3:
		_spinner(Vector3(-4 + intIndex * 2, 1.5, 0), Color(0.9, 0.3, 0.3), Node.PROCESS_MODE_PAUSABLE)
	_spinner(Vector3(3, 1.5, 0), Color(0.3, 0.9, 0.4), Node.PROCESS_MODE_ALWAYS)
	_spinner(Vector3(5, 1.5, 0), Color(0.3, 0.5, 1.0), Node.PROCESS_MODE_WHEN_PAUSED)
	for intIndex in 12:
		LevelBuilder.add_rigid_box(self, Vector3(randf_range(-3, 3), 4 + intIndex * 1.2, randf_range(-3, -1)), Vector3.ONE * 0.6)

	var nodUi := CanvasLayer.new()
	_nodClock.position = Vector2(12, 80)
	_nodClock.add_theme_font_size_override("font_size", 22)
	nodUi.add_child(_nodClock)
	add_child(nodUi)
	var nodMenu := preload("res://ui/pause_menu.tscn").instantiate() as PauseMenu
	add_child(nodMenu)
	nodMenu.paused_changed.connect(func(bolPaused: bool) -> void: print("paused: ", bolPaused))
	DemoOverlay.set_help("Esc to pause/resume. Compare which cubes keep spinning.")


func _process(fltDelta: float) -> void:
	_fltElapsed += fltDelta  # stops while paused because this node is PAUSABLE
	_nodClock.text = "Game time: %.1fs  (paused: %s)" % [_fltElapsed, get_tree().paused]


func _spinner(vc3Pos: Vector3, colColor: Color, intMode: Node.ProcessMode) -> void:
	var nodMeshInstance3D := MeshInstance3D.new()
	var resBoxMesh := BoxMesh.new()
	nodMeshInstance3D.mesh = resBoxMesh
	nodMeshInstance3D.material_override = LevelBuilder.material(colColor)
	nodMeshInstance3D.position = vc3Pos
	nodMeshInstance3D.process_mode = intMode
	# A script-less node can still animate via a Tween bound to it: the tween
	# follows the node's process_mode, so it pauses (or not) the same way.
	var objTween := nodMeshInstance3D.create_tween().set_loops()
	objTween.tween_property(nodMeshInstance3D, "rotation:y", TAU, 2.0).as_relative()
	add_child(nodMeshInstance3D)
