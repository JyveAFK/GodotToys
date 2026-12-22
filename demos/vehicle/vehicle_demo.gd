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

var player: PlayerFPS
var car: Car
var ball_car: BallCar
var _active_vehicle: Node = null
var _speed_label := Label.new()
var _hud: PlayerHUD


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(400, 400))
	# Ramps, a bumpy section and obstacles to drive into.
	LevelBuilder.add_ramp(self, Vector3(0, 0.6, -40), Vector3(8, 0.4, 10), 12.0)  # +angle: rises away from you along -Z
	LevelBuilder.add_ramp(self, Vector3(30, 1.2, -20), Vector3(8, 0.4, 14), 18.0, Color(0.6, 0.4, 0.3))
	for i in 12:  # speed bumps
		LevelBuilder.add_box(self, Vector3(-40, 0.05, -10 - i * 3), Vector3(8, 0.3, 0.6), Color(0.9, 0.8, 0.2), null, Vector3(0, 0, 0))
	for i in 10:
		for j in 3:
			LevelBuilder.add_rigid_box(self, Vector3(-20 + j * 1.05, 0.5, -20 - i * 1.05), Vector3.ONE, Color(0.9, 0.6, 0.2), 20.0)
	for i in 12:  # slalom posts
		LevelBuilder.add_box(self, Vector3(25, 0.75, 20 + i * 8), Vector3(0.6, 1.5, 0.6), Color(1, 0.5, 0.1))

	car = CAR_SCENE.instantiate() as Car
	car.position = Vector3(-3, 1, -6)
	add_child(car)
	# Set the position BEFORE add_child: BallCar detaches its ball and model into
	# world space (top_level) in _ready, so moving the root afterwards does nothing.
	ball_car = BALL_CAR_SCENE.instantiate() as BallCar
	ball_car.position = Vector3(4, 0, -6)
	add_child(ball_car)

	player = PLAYER_SCENE.instantiate() as PlayerFPS
	add_child(player)
	player.teleport(Vector3(0, 0.1, 2))

	_hud = PlayerHUD.new()
	add_child(_hud)
	_hud.connect_player(player)
	_speed_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_speed_label.position = Vector2(-220, -70)
	_speed_label.add_theme_font_size_override("font_size", 36)
	_speed_label.visible = false
	_hud.add_child(_speed_label)

	for vehicle: Node in [car, ball_car]:
		vehicle.driver_entered.connect(_on_driver_entered.bind(vehicle))
		vehicle.driver_exited.connect(_on_driver_exited.bind(vehicle))
		vehicle.speed_changed.connect(func(kmh: float) -> void:
			if vehicle == _active_vehicle:
				_speed_label.text = "%d km/h" % kmh)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	_set_help()


func _on_driver_entered(_driver: Node, vehicle: Node) -> void:
	_active_vehicle = vehicle
	player.controls_enabled = false
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED  # also removes it from physics
	_hud.prompt.text = ""
	_hud.crosshair.visible = false
	_speed_label.visible = true
	_set_help()


func _on_driver_exited(_driver: Node, vehicle: Node) -> void:
	_active_vehicle = null
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.visible = true
	player.controls_enabled = true
	player.teleport(vehicle.get_exit_position(), vehicle.get_exit_yaw())
	player.camera.make_current()
	_hud.crosshair.visible = true
	_speed_label.visible = false
	_set_help()


func _set_help() -> void:
	if _active_vehicle == car:
		DemoOverlay.set_help("RED car (VehicleBody3D): W/S throttle & brake/reverse  A/D steer  Space handbrake  R flip  E get out")
	elif _active_vehicle == ball_car:
		DemoOverlay.set_help("BLUE car (rolling ball): W/S drive  A/D steer  R reset  E get out.  Try the speed bumps on the left!")
	else:
		DemoOverlay.set_help("Two cars: RED = VehicleBody3D simulation, BLUE = arcade rolling-ball method.\nLook at one and press E to drive.  WASD + mouse to walk")
