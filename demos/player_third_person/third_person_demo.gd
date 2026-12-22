extends Node3D
## Third-person playground. Walk behind the wall to see the SpringArm3D pull
## the camera in instead of clipping through it.

const PLAYER_SCENE := preload("res://demos/player_third_person/player_third_person.tscn")


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self)
	LevelBuilder.add_test_course(self)
	for intIndex in 8:  # pillars to orbit the camera around
		var fltAngle := TAU * intIndex / 8.0
		LevelBuilder.add_box(self, Vector3(cos(fltAngle) * 14, 2, sin(fltAngle) * 14), Vector3(1.2, 4, 1.2), Color(0.6, 0.55, 0.5))
	var nodPlayer := PLAYER_SCENE.instantiate() as Node3D
	add_child(nodPlayer)
	nodPlayer.position = Vector3(0, 0.1, 4)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("WASD move (camera-relative)  Mouse orbit  Wheel zoom  Shift sprint  Space jump  Esc pause")
