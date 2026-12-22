extends Node3D
## First-person controller playground: stairs, ramps (one too steep), a
## crouch tunnel, a jump block and pushable crates.

const PLAYER_SCENE := preload("res://demos/player_fps/player_fps.tscn")


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self)
	LevelBuilder.add_test_course(self)

	var player := PLAYER_SCENE.instantiate() as PlayerFPS
	add_child(player)
	player.teleport(Vector3(0, 0.1, 4))

	var hud := PlayerHUD.new()
	add_child(hud)
	hud.connect_player(player)

	# A pause menu works the same in every 3D demo: just add it.
	add_child(preload("res://ui/pause_menu.tscn").instantiate())

	DemoOverlay.set_help("WASD move  Mouse look  Shift sprint  Ctrl/C crouch  Space jump (hold = higher)\n" +
		"Try: walking off ledges then jumping (coyote time), the crouch tunnel, the steep red ramp.  Esc pause")
