extends Node3D
## Procedural geometry demo: noise terrain (SurfaceTool), a water plane, and
## a hand-built ArrayMesh (a faceted gem) to show the raw-arrays API.
## Drag with the right mouse button to orbit; wheel to zoom.

var _nodTerrain := TerrainGenerator.new()
var _nodInfo := Label.new()
var _nodCamPivot := Node3D.new()
var _nodCam := Camera3D.new()
var _nodGem: MeshInstance3D


func _ready() -> void:
	LevelBuilder.add_environment(self)
	add_child(_nodTerrain)
	_nodTerrain.generated.connect(func(intVerts: int, intMs: int) -> void:
		_nodInfo.text = "%d vertices, %d trees, generated in %d ms" % [intVerts, _nodTerrain._nodTrees.multimesh.instance_count, intMs])
	_nodTerrain.generate()

	var nodWater := MeshInstance3D.new()
	var resPlane := PlaneMesh.new()
	resPlane.size = Vector2(_nodTerrain.fltSize, _nodTerrain.fltSize)
	nodWater.mesh = resPlane
	var resStandardMaterial3D := StandardMaterial3D.new()
	resStandardMaterial3D.albedo_color = Color(0.2, 0.45, 0.7, 0.7)
	resStandardMaterial3D.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	resStandardMaterial3D.roughness = 0.1
	nodWater.material_override = resStandardMaterial3D
	nodWater.position.y = _nodTerrain.fltHeight * _nodTerrain.fltWaterLevel * 0.85
	add_child(nodWater)

	_nodGem = MeshInstance3D.new()
	_nodGem.mesh = build_gem_mesh(8, 1.2, 1.0, 2.0)
	_nodGem.position = Vector3(0, _nodTerrain.fltHeight + 4, 0)
	add_child(_nodGem)

	add_child(_nodCamPivot)
	_nodCamPivot.rotation_degrees = Vector3(-35, 30, 0)
	_nodCamPivot.add_child(_nodCam)
	_nodCam.position.z = 70
	_build_ui()
	DemoOverlay.set_help("Change the sliders and press Generate. RMB drag: orbit  Wheel: zoom")


func _process(fltDelta: float) -> void:
	_nodGem.rotate_y(fltDelta)


func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var vc2Relative := (resEvent as InputEventMouseMotion).relative
		_nodCamPivot.rotation.y -= vc2Relative.x * 0.005
		_nodCamPivot.rotation.x = clampf(_nodCamPivot.rotation.x - vc2Relative.y * 0.005, -1.5, -0.1)
	elif resEvent is InputEventMouseButton and resEvent.pressed:
		var intMouseButton := (resEvent as InputEventMouseButton).button_index
		if intMouseButton == MOUSE_BUTTON_WHEEL_UP:
			_nodCam.position.z = maxf(_nodCam.position.z - 4, 10)
		elif intMouseButton == MOUSE_BUTTON_WHEEL_DOWN:
			_nodCam.position.z = minf(_nodCam.position.z + 4, 200)


## ArrayMesh from raw arrays: each face gets its own vertices so it can have
## a flat normal (shared vertices would smooth the facets away).
static func build_gem_mesh(intSides: int, fltRadius: float, fltTopH: float, fltBottomH: float) -> ArrayMesh:
	var vc3VertArray := PackedVector3Array()
	var vc3NormalArray := PackedVector3Array()
	var colColorArray := PackedColorArray()
	var vc3Top := Vector3(0, fltTopH, 0)
	var vc3Bottom := Vector3(0, -fltBottomH, 0)
	for intIndex in intSides:
		var vc3CornerA := Vector3.FORWARD.rotated(Vector3.UP, TAU * intIndex / intSides) * fltRadius
		var vc3CornerB := Vector3.FORWARD.rotated(Vector3.UP, TAU * (intIndex + 1) / intSides) * fltRadius
		var colFace := Color.from_hsv(float(intIndex) / intSides, 0.5, 1.0)
		# Godot uses clockwise winding for front faces.
		for vc3TriArray: Array in [[vc3Top, vc3CornerB, vc3CornerA], [vc3Bottom, vc3CornerA, vc3CornerB]]:
			var vc3Normal: Vector3 = (vc3TriArray[2] - vc3TriArray[0]).cross(vc3TriArray[1] - vc3TriArray[0]).normalized()
			for vc3Vertex: Vector3 in vc3TriArray:
				vc3VertArray.append(vc3Vertex)
				vc3NormalArray.append(vc3Normal)
				colColorArray.append(colFace)
	var objArray := []
	objArray.resize(Mesh.ARRAY_MAX)
	objArray[Mesh.ARRAY_VERTEX] = vc3VertArray
	objArray[Mesh.ARRAY_NORMAL] = vc3NormalArray
	objArray[Mesh.ARRAY_COLOR] = colColorArray
	var resMesh := ArrayMesh.new()
	resMesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, objArray)
	var resMat := StandardMaterial3D.new()
	resMat.vertex_color_use_as_albedo = true
	resMat.metallic = 0.6
	resMat.roughness = 0.15
	resMesh.surface_set_material(0, resMat)
	return resMesh


func _build_ui() -> void:
	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodPanel := VBoxContainer.new()
	nodPanel.position = Vector2(12, 80)
	nodPanel.custom_minimum_size.x = 280
	nodUi.add_child(nodPanel)
	_slider(nodPanel, "Seed", 1, 999, 1, _nodTerrain.intNoiseSeed, func(fltValue: float) -> void: _nodTerrain.intNoiseSeed = int(fltValue))
	_slider(nodPanel, "Frequency", 0.005, 0.08, 0.001, _nodTerrain.fltFrequency, func(fltValue: float) -> void: _nodTerrain.fltFrequency = fltValue)
	_slider(nodPanel, "Height", 1, 30, 0.5, _nodTerrain.fltHeight, func(fltValue: float) -> void: _nodTerrain.fltHeight = fltValue)
	_slider(nodPanel, "Octaves", 1, 8, 1, _nodTerrain.intOctaves, func(fltValue: float) -> void: _nodTerrain.intOctaves = int(fltValue))
	_slider(nodPanel, "Resolution", 16, 256, 16, _nodTerrain.intResolution, func(fltValue: float) -> void: _nodTerrain.intResolution = int(fltValue))
	_slider(nodPanel, "Trees", 0, 5000, 100, _nodTerrain.intTreeCount, func(fltValue: float) -> void: _nodTerrain.intTreeCount = int(fltValue))
	var nodGen := Button.new()
	nodGen.text = "Generate"
	nodGen.pressed.connect(_nodTerrain.generate)
	nodPanel.add_child(nodGen)
	nodPanel.add_child(_nodInfo)


func _slider(nodParent: Node, strLabel: String, fltLo: float, fltHi: float, fltStep: float, fltValue: float, objCallable: Callable) -> void:
	var nodLabel := Label.new()
	nodParent.add_child(nodLabel)
	var nodHSlider := HSlider.new()
	nodHSlider.min_value = fltLo
	nodHSlider.max_value = fltHi
	nodHSlider.step = fltStep
	nodHSlider.value = fltValue
	nodLabel.text = "%s: %s" % [strLabel, fltValue]
	nodHSlider.value_changed.connect(func(fltValue: float) -> void:
		nodLabel.text = "%s: %s" % [strLabel, fltValue]
		objCallable.call(fltValue))
	nodParent.add_child(nodHSlider)
