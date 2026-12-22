class_name TerrainGenerator
extends MeshInstance3D
## Generates a heightmap terrain mesh from FastNoiseLite with SurfaceTool,
## colours it by height, builds matching collision, and scatters trees with a
## MultiMeshInstance3D (thousands of instances in a single draw call).
##
##   var nodTerrain := TerrainGenerator.new()
##   nodTerrain.fltSize = 64; nodTerrain.intResolution = 128; nodTerrain.fltHeight = 8.0
##   add_child(nodTerrain)  # generates in _ready; call generate() again after changes

signal generated(vertex_count: int, ms: int)

@export var fltSize := 64.0          ## metres across
@export var intResolution := 96      ## quads per side
@export var fltHeight := 8.0
@export var intNoiseSeed := 1
@export var fltFrequency := 0.025
@export var intOctaves := 4
@export var intTreeCount := 800
@export var fltWaterLevel := 0.25   ## 0..1 of height

var resNoise := FastNoiseLite.new()
var _nodBody := StaticBody3D.new()
var _nodShape := CollisionShape3D.new()
var _nodTrees := MultiMeshInstance3D.new()


func _ready() -> void:
	_nodBody.add_child(_nodShape)
	add_child(_nodBody)
	add_child(_nodTrees)
	generate()


func height_at(fltX: float, fltZ: float) -> float:
	# get_noise_2d returns -1..1; remap to 0..1, then shape it so valleys are
	# flatter and peaks sharper (pow), a common trick for nicer terrain.
	var fltCount := (resNoise.get_noise_2d(fltX, fltZ) + 1.0) * 0.5
	return pow(fltCount, 1.6) * fltHeight


func generate() -> void:
	var intStart := Time.get_ticks_msec()
	resNoise.seed = intNoiseSeed
	resNoise.frequency = fltFrequency
	resNoise.fractal_octaves = intOctaves
	resNoise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH

	var objSurfaceTool := SurfaceTool.new()
	objSurfaceTool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fltStep := fltSize / intResolution
	var fltHalf := fltSize / 2.0
	# Vertices on a (resolution+1)^2 grid...
	for intZi in intResolution + 1:
		for intXi in intResolution + 1:
			var fltX := intXi * fltStep - fltHalf
			var fltZ := intZi * fltStep - fltHalf
			var fltY := height_at(fltX, fltZ)
			objSurfaceTool.set_color(_color_for(fltY))
			objSurfaceTool.set_uv(Vector2(float(intXi) / intResolution, float(intZi) / intResolution))
			objSurfaceTool.add_vertex(Vector3(fltX, fltY, fltZ))
	# ...joined into two triangles per quad, using indices so vertices are shared.
	var intRow := intResolution + 1
	for intZi in intResolution:
		for intXi in intResolution:
			var intIndex := intZi * intRow + intXi
			objSurfaceTool.add_index(intIndex)
			objSurfaceTool.add_index(intIndex + 1)
			objSurfaceTool.add_index(intIndex + intRow)
			objSurfaceTool.add_index(intIndex + 1)
			objSurfaceTool.add_index(intIndex + intRow + 1)
			objSurfaceTool.add_index(intIndex + intRow)
	objSurfaceTool.generate_normals()
	var resArrayMesh := objSurfaceTool.commit()
	var resMat := StandardMaterial3D.new()
	resMat.vertex_color_use_as_albedo = true
	resMat.roughness = 0.95
	resArrayMesh.surface_set_material(0, resMat)
	mesh = resArrayMesh

	# Collision: a trimesh shape from the same mesh (concave, static only).
	_nodShape.shape = resArrayMesh.create_trimesh_shape()
	_scatter_trees()
	generated.emit((intResolution + 1) * (intResolution + 1), Time.get_ticks_msec() - intStart)


func _color_for(fltY: float) -> Color:
	var fltHeight01 := fltY / fltHeight
	if fltHeight01 < fltWaterLevel:
		return Color(0.76, 0.7, 0.5)   # sand / shore
	if fltHeight01 < 0.55:
		return Color(0.3, 0.55, 0.25).lerp(Color(0.25, 0.42, 0.2), (fltHeight01 - fltWaterLevel) / 0.3)
	if fltHeight01 < 0.75:
		return Color(0.45, 0.42, 0.38) # rock
	return Color(0.95, 0.95, 0.97)     # snow


func _scatter_trees() -> void:
	var resTreeMesh := CylinderMesh.new()  # a cone: top radius 0
	resTreeMesh.top_radius = 0.0
	resTreeMesh.bottom_radius = 0.6
	resTreeMesh.height = 2.2
	var resStandardMaterial3D := StandardMaterial3D.new()
	resStandardMaterial3D.albedo_color = Color(0.15, 0.35, 0.18)
	resTreeMesh.material = resStandardMaterial3D
	var resMultiMesh := MultiMesh.new()
	resMultiMesh.transform_format = MultiMesh.TRANSFORM_3D
	resMultiMesh.mesh = resTreeMesh
	var objRng := RandomNumberGenerator.new()
	objRng.seed = intNoiseSeed
	var trnPlacedArray: Array[Transform3D] = []
	var fltHalf := fltSize / 2.0
	for intIndex in intTreeCount * 3:  # try more spots than needed, keep the good ones
		if trnPlacedArray.size() >= intTreeCount:
			break
		var fltX := objRng.randf_range(-fltHalf, fltHalf)
		var fltZ := objRng.randf_range(-fltHalf, fltHalf)
		var fltY := height_at(fltX, fltZ)
		var fltHeight01 := fltY / fltHeight
		if fltHeight01 < fltWaterLevel + 0.03 or fltHeight01 > 0.6:
			continue  # no trees on beaches, rock or snow
		var fltScale := objRng.randf_range(0.7, 1.4)
		var trnBasis := Basis(Vector3.UP, objRng.randf() * TAU).scaled(Vector3(fltScale, fltScale, fltScale))
		trnPlacedArray.append(Transform3D(trnBasis, Vector3(fltX, fltY + 1.0 * fltScale, fltZ)))
	resMultiMesh.instance_count = trnPlacedArray.size()
	for intIndex in trnPlacedArray.size():
		resMultiMesh.set_instance_transform(intIndex, trnPlacedArray[intIndex])
	_nodTrees.multimesh = resMultiMesh
