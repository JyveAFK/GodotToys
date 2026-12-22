extends Node3D
## Vehicle demo with two cars that work differently:
##   RED  - Car: VehicleBody3D + VehicleWheel3D (raycast suspension "simulation")
##   BLUE - BallCar: the arcade "rolling ball" method (one sphere + a visual model)
## Walk up to either one and press E to drive, E again to get out.
##
## Both cars share the same small interface, so this script treats them alike:
##   signals driver_entered / driver_exited / speed_changed
##   methods interact(), exit(), get_exit_position(), get_exit_yaw(), camera
## Handing control between "pawns":
##   * disable the on-foot player (controls_enabled, hide, process off)
##   * make the car's camera current
##   * on exit, teleport the player beside the car and restore everything.

const PLAYER_SCENE := preload("res://demos/player_fps/player_fps.tscn")
const CAR_SCENE := preload("res://demos/vehicle/car.tscn")
const BALL_CAR_SCENE := preload("res://demos/vehicle/ball_car.tscn")

var nodPlayer: PlayerFPS
var nodCar: Car
var nodBallCar: BallCar
var _nodActiveVehicle: Node = null
var _nodSpeedLabel := Label.new()
var _nodHud: PlayerHUD


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(400, 400))
	# Ramps, a bumpy section and obstacles to drive into.
	LevelBuilder.add_ramp(self, Vector3(0, 0.6, -40), Vector3(8, 0.4, 10), 12.0)  # +angle: rises away from you along -Z
	LevelBuilder.add_ramp(self, Vector3(30, 1.2, -20), Vector3(8, 0.4, 14), 18.0, Color(0.6, 0.4, 0.3))
	for intIndex in 12:  # speed bumps
		LevelBuilder.add_box(self, Vector3(-40, 0.05, -10 - intIndex * 3), Vector3(8, 0.3, 0.6), Color(0.9, 0.8, 0.2), null, Vector3(0, 0, 0))
	for intIndex in 10:
		for intInner in 3:
			LevelBuilder.add_rigid_box(self, Vector3(-20 + intInner * 1.05, 0.5, -20 - intIndex * 1.05), Vector3.ONE, Color(0.9, 0.6, 0.2), 20.0)
	for intIndex in 12:  # slalom posts
		LevelBuilder.add_box(self, Vector3(25, 0.75, 20 + intIndex * 8), Vector3(0.6, 1.5, 0.6), Color(1, 0.5, 0.1))

	nodCar = CAR_SCENE.instantiate() as Car
	nodCar.position = Vector3(-3, 1, -6)
	add_child(nodCar)
	# Set the position BEFORE add_child: BallCar detaches its ball and model into
	# world space (top_level) in _ready, so moving the root afterwards does nothing.
	nodBallCar = BALL_CAR_SCENE.instantiate() as BallCar
	nodBallCar.position = Vector3(4, 0, -6)
	add_child(nodBallCar)

	nodPlayer = PLAYER_SCENE.instantiate() as PlayerFPS
	add_child(nodPlayer)
	nodPlayer.teleport(Vector3(0, 0.1, 2))

	_nodHud = PlayerHUD.new()
	add_child(_nodHud)
	_nodHud.connect_player(nodPlayer)
	_nodSpeedLabel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_nodSpeedLabel.position = Vector2(-220, -70)
	_nodSpeedLabel.add_theme_font_size_override("font_size", 36)
	_nodSpeedLabel.visible = false
	_nodHud.add_child(_nodSpeedLabel)

	for nodVehicle: Node in [nodCar, nodBallCar]:
		nodVehicle.driver_entered.connect(_on_driver_entered.bind(nodVehicle))
		nodVehicle.driver_exited.connect(_on_driver_exited.bind(nodVehicle))
		nodVehicle.speed_changed.connect(func(fltKmh: float) -> void:
			if nodVehicle == _nodActiveVehicle:
				_nodSpeedLabel.text = "%d km/h" % fltKmh)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	_set_help()


func _on_driver_entered(_nodDriver: Node, nodVehicle: Node) -> void:
	_nodActiveVehicle = nodVehicle
	nodPlayer.bolControlsEnabled = false
	nodPlayer.visible = false
	nodPlayer.process_mode = Node.PROCESS_MODE_DISABLED  # also removes it from physics
	_nodHud.nodPrompt.text = ""
	_nodHud.nodCrosshair.visible = false
	_nodSpeedLabel.visible = true
	_set_help()


func _on_driver_exited(_nodDriver: Node, nodVehicle: Node) -> void:
	_nodActiveVehicle = null
	nodPlayer.process_mode = Node.PROCESS_MODE_INHERIT
	nodPlayer.visible = true
	nodPlayer.bolControlsEnabled = true
	nodPlayer.teleport(nodVehicle.get_exit_position(), nodVehicle.get_exit_yaw())
	nodPlayer.nodCamera.make_current()
	_nodHud.nodCrosshair.visible = true
	_nodSpeedLabel.visible = false
	_set_help()


func _set_help() -> void:
	if _nodActiveVehicle == nodCar:
		DemoOverlay.set_help("RED car (VehicleBody3D): W/S throttle & brake/reverse  A/D steer  Space handbrake  R flip  E get out")
	elif _nodActiveVehicle == nodBallCar:
		DemoOverlay.set_help("BLUE car (rolling ball): W/S drive  A/D steer  R reset  E get out.  Try the speed bumps on the left!")
	else:
		DemoOverlay.set_help("Two cars: RED = VehicleBody3D simulation, BLUE = arcade rolling-ball method.\nLook at one and press E to drive.  WASD + mouse to walk")
