class_name TerrainGenerator
extends MeshInstance3D
## Generates a heightmap terrain mesh from FastNoiseLite with SurfaceTool,
## colours it by height, builds matching collision, and scatters trees with a
## MultiMeshInstance3D (thousands of instances in a single draw call).
##
##   var t := TerrainGenerator.new()
##   t.size = 64; t.resolution = 128; t.height = 8.0
##   add_child(t)  # generates in _ready; call generate() again after changes

signal generated(vertex_count: int, ms: int)

@export var size := 64.0          ## metres across
@export var resolution := 96      ## quads per side
@export var height := 8.0
@export var noise_seed := 1
@export var frequency := 0.025
@export var octaves := 4
@export var tree_count := 800
@export var water_level := 0.25   ## 0..1 of height

var noise := FastNoiseLite.new()
var _body := StaticBody3D.new()
var _shape := CollisionShape3D.new()
var _trees := MultiMeshInstance3D.new()


func _ready() -> void:
	_body.add_child(_shape)
	add_child(_body)
	add_child(_trees)
	generate()


func height_at(x: float, z: float) -> float:
	# get_noise_2d returns -1..1; remap to 0..1, then shape it so valleys are
	# flatter and peaks sharper (pow), a common trick for nicer terrain.
	var n := (noise.get_noise_2d(x, z) + 1.0) * 0.5
	return pow(n, 1.6) * height


func generate() -> void:
	var start := Time.get_ticks_msec()
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := size / resolution
	var half := size / 2.0
	# Vertices on a (resolution+1)^2 grid...
	for zi in resolution + 1:
		for xi in resolution + 1:
			var x := xi * step - half
			var z := zi * step - half
			var y := height_at(x, z)
			st.set_color(_color_for(y))
			st.set_uv(Vector2(float(xi) / resolution, float(zi) / resolution))
			st.add_vertex(Vector3(x, y, z))
	# ...joined into two triangles per quad, using indices so vertices are shared.
	var row := resolution + 1
	for zi in resolution:
		for xi in resolution:
			var i := zi * row + xi
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(i + row)
			st.add_index(i + 1)
			st.add_index(i + row + 1)
			st.add_index(i + row)
	st.generate_normals()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	m.surface_set_material(0, mat)
	mesh = m

	# Collision: a trimesh shape from the same mesh (concave, static only).
	_shape.shape = m.create_trimesh_shape()
	_scatter_trees()
	generated.emit((resolution + 1) * (resolution + 1), Time.get_ticks_msec() - start)


func _color_for(y: float) -> Color:
	var t := y / height
	if t < water_level:
		return Color(0.76, 0.7, 0.5)   # sand / shore
	if t < 0.55:
		return Color(0.3, 0.55, 0.25).lerp(Color(0.25, 0.42, 0.2), (t - water_level) / 0.3)
	if t < 0.75:
		return Color(0.45, 0.42, 0.38) # rock
	return Color(0.95, 0.95, 0.97)     # snow


func _scatter_trees() -> void:
	var tree_mesh := CylinderMesh.new()  # a cone: top radius 0
	tree_mesh.top_radius = 0.0
	tree_mesh.bottom_radius = 0.6
	tree_mesh.height = 2.2
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.15, 0.35, 0.18)
	tree_mesh.material = tm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tree_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	var placed: Array[Transform3D] = []
	var half := size / 2.0
	for i in tree_count * 3:  # try more spots than needed, keep the good ones
		if placed.size() >= tree_count:
			break
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var y := height_at(x, z)
		var t := y / height
		if t < water_level + 0.03 or t > 0.6:
			continue  # no trees on beaches, rock or snow
		var s := rng.randf_range(0.7, 1.4)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		placed.append(Transform3D(basis, Vector3(x, y + 1.0 * s, z)))
	mm.instance_count = placed.size()
	for i in placed.size():
		mm.set_instance_transform(i, placed[i])
	_trees.multimesh = mm
