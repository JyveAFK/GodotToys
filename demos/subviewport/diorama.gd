extends Node3D
## A complete, separate 3D scene: its own sky, sun, camera and objects.
## subviewport_demo.tscn shows it inside a SubViewport with own_world_3d = true,
## so it lives in a different World3D: the main scene's lights, environment
## and physics don't touch it, and it doesn't appear in the main world.
## You can also run this scene on its own (F6) - it doesn't know it's on a TV.

var _orbit := 0.0
@onready var _cam: Camera3D = $Camera3D
@onready var _spinners: Node3D = $Spinners


func _ready() -> void:
	$Sun.rotation_degrees = Vector3(-35, 40, 0)
	# A sunset sky, deliberately different from the main scene's.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.15, 0.4)
	sky_mat.sky_horizon_color = Color(1.0, 0.5, 0.3)
	sky_mat.ground_horizon_color = Color(0.5, 0.25, 0.2)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	$WorldEnvironment.environment = env

	var island := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.0
	cyl.bottom_radius = 2.5
	cyl.height = 1.5
	island.mesh = cyl
	island.position.y = -0.75
	island.material_override = LevelBuilder.material(Color(0.35, 0.6, 0.3))
	add_child(island)
	for i in 5:
		var mi := MeshInstance3D.new()
		var shapes: Array[Mesh] = [BoxMesh.new(), SphereMesh.new(), TorusMesh.new(), PrismMesh.new(), CylinderMesh.new()]
		mi.mesh = shapes[i]
		mi.material_override = LevelBuilder.material(Color.from_hsv(i / 5.0, 0.6, 0.95), 0.3)
		var a := TAU * i / 5.0
		mi.position = Vector3(cos(a) * 2.2, 0.8, sin(a) * 2.2)
		_spinners.add_child(mi)


func _process(delta: float) -> void:
	_spinners.rotate_y(delta * 0.6)
	for c in _spinners.get_children():
		(c as Node3D).rotate_x(delta * 1.5)
	_orbit += delta * 0.25
	_cam.position = Vector3(cos(_orbit) * 7.0, 3.0, sin(_orbit) * 7.0)
	_cam.look_at(Vector3(0, 0.5, 0))
