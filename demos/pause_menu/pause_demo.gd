extends Node3D
## Pause demo. Press Esc. Watch which things keep moving:
##   red cubes   - PROCESS_MODE_PAUSABLE (default): stop when paused
##   green cube  - PROCESS_MODE_ALWAYS: keeps spinning
##   blue cube   - PROCESS_MODE_WHEN_PAUSED: only spins while paused
##   rigid boxes - physics stops too
## The pause menu itself is ui/pause_menu.tscn (PROCESS_MODE_ALWAYS).

var _clock := Label.new()
var _elapsed := 0.0


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(30, 30))
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5, 10)
	add_child(cam)
	cam.look_at(Vector3(0, 1, 0))
	for i in 3:
		_spinner(Vector3(-4 + i * 2, 1.5, 0), Color(0.9, 0.3, 0.3), Node.PROCESS_MODE_PAUSABLE)
	_spinner(Vector3(3, 1.5, 0), Color(0.3, 0.9, 0.4), Node.PROCESS_MODE_ALWAYS)
	_spinner(Vector3(5, 1.5, 0), Color(0.3, 0.5, 1.0), Node.PROCESS_MODE_WHEN_PAUSED)
	for i in 12:
		LevelBuilder.add_rigid_box(self, Vector3(randf_range(-3, 3), 4 + i * 1.2, randf_range(-3, -1)), Vector3.ONE * 0.6)

	var ui := CanvasLayer.new()
	_clock.position = Vector2(12, 80)
	_clock.add_theme_font_size_override("font_size", 22)
	ui.add_child(_clock)
	add_child(ui)
	var menu := preload("res://ui/pause_menu.tscn").instantiate() as PauseMenu
	add_child(menu)
	menu.paused_changed.connect(func(p: bool) -> void: print("paused: ", p))
	DemoOverlay.set_help("Esc to pause/resume. Compare which cubes keep spinning.")


func _process(delta: float) -> void:
	_elapsed += delta  # stops while paused because this node is PAUSABLE
	_clock.text = "Game time: %.1fs  (paused: %s)" % [_elapsed, get_tree().paused]


func _spinner(pos: Vector3, color: Color, mode: Node.ProcessMode) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	mi.mesh = m
	mi.material_override = LevelBuilder.material(color)
	mi.position = pos
	mi.process_mode = mode
	# A script-less node can still animate via a Tween bound to it: the tween
	# follows the node's process_mode, so it pauses (or not) the same way.
	var t := mi.create_tween().set_loops()
	t.tween_property(mi, "rotation:y", TAU, 2.0).as_relative()
	add_child(mi)
