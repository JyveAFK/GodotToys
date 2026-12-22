extends Node3D
## The "heavy" scene loaded by the async loading demo: ~2000 MeshInstance3D
## nodes saved in big_level.tscn. It only adds a camera, sun and help text.


func _ready() -> void:
	LevelBuilder.add_environment(self)
	var nodCam := Camera3D.new()
	add_child(nodCam)
	nodCam.position = Vector3(45, 35, 45)
	nodCam.look_at(Vector3.ZERO)
	var objTween := create_tween().set_loops()
	objTween.tween_method(func(fltAngle: float) -> void:
		nodCam.position = Vector3(cos(fltAngle) * 60, 35, sin(fltAngle) * 60)
		nodCam.look_at(Vector3.ZERO), 0.0, TAU, 30.0)
	DemoOverlay.set_help("Loaded %d blocks on a background thread. F1 to return." % $Blocks.get_child_count())
