extends Node3D
## A complete, separate 3D scene: its own sky, sun, camera and objects.
## subviewport_demo.tscn shows it inside a SubViewport with own_world_3d = true,
## so it lives in a different World3D: the main scene's lights, environment
## and physics don't touch it, and it doesn't appear in the main world.
## You can also run this scene on its own (F6) - it doesn't know it's on a TV.

var _fltOrbit := 0.0
@onready var _nodCam: Camera3D = $Camera3D
@onready var _nodSpinners: Node3D = $Spinners


func _ready() -> void:
	$Sun.rotation_degrees = Vector3(-35, 40, 0)
	# A sunset sky, deliberately different from the main scene's.
	var resSkyMat := ProceduralSkyMaterial.new()
	resSkyMat.sky_top_color = Color(0.25, 0.15, 0.4)
	resSkyMat.sky_horizon_color = Color(1.0, 0.5, 0.3)
	resSkyMat.ground_horizon_color = Color(0.5, 0.25, 0.2)
	var resSky := Sky.new()
	resSky.sky_material = resSkyMat
	var resEnv := Environment.new()
	resEnv.background_mode = Environment.BG_SKY
	resEnv.sky = resSky
	resEnv.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	resEnv.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	$WorldEnvironment.environment = resEnv

	var nodIsland := MeshInstance3D.new()
	var resCyl := CylinderMesh.new()
	resCyl.top_radius = 4.0
	resCyl.bottom_radius = 2.5
	resCyl.height = 1.5
	nodIsland.mesh = resCyl
	nodIsland.position.y = -0.75
	nodIsland.material_override = LevelBuilder.material(Color(0.35, 0.6, 0.3))
	add_child(nodIsland)
	for intIndex in 5:
		var nodMeshInstance3D := MeshInstance3D.new()
		var resShapeArray: Array[Mesh] = [BoxMesh.new(), SphereMesh.new(), TorusMesh.new(), PrismMesh.new(), CylinderMesh.new()]
		nodMeshInstance3D.mesh = resShapeArray[intIndex]
		nodMeshInstance3D.material_override = LevelBuilder.material(Color.from_hsv(intIndex / 5.0, 0.6, 0.95), 0.3)
		var fltAngle := TAU * intIndex / 5.0
		nodMeshInstance3D.position = Vector3(cos(fltAngle) * 2.2, 0.8, sin(fltAngle) * 2.2)
		_nodSpinners.add_child(nodMeshInstance3D)


func _process(fltDelta: float) -> void:
	_nodSpinners.rotate_y(fltDelta * 0.6)
	for nodNode in _nodSpinners.get_children():
		(nodNode as Node3D).rotate_x(fltDelta * 1.5)
	_fltOrbit += fltDelta * 0.25
	_nodCam.position = Vector3(cos(_fltOrbit) * 7.0, 3.0, sin(_fltOrbit) * 7.0)
	_nodCam.look_at(Vector3(0, 0.5, 0))
