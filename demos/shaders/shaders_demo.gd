extends Node3D
## Shader demo. Each object uses a .gdshader in this folder; the sliders call
## ShaderMaterial.set_shader_parameter() - the same call you'd use from game
## code (e.g. dissolve an enemy on death with a Tween).
##
##   dissolve.gdshader          noise cut-off with a burning edge
##   fresnel_rim.gdshader       rim glow (shields, selection)
##   toon.gdshader +
##   outline.gdshader           anime cel shading + inverted-hull outline (next_pass)
##   interior_mapping.gdshader  fake rooms behind flat windows
##   water_wave.gdshader        vertex-displaced water
##   hit_flash.gdshader         2D flash (used in the top-down demo)
##
## RMB drag to orbit, wheel to zoom - walk the camera sideways past the
## building to see the interior parallax.

var _resDissolveMat := ShaderMaterial.new()
var _resRimMat := ShaderMaterial.new()
var _resWaterMat := ShaderMaterial.new()
var _resToonMatArray: Array[ShaderMaterial] = []
var _resOutlineMat := ShaderMaterial.new()
var _resWindowMatArray: Array[ShaderMaterial] = []

var _nodPivot := Node3D.new()
var _nodCam := Camera3D.new()


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(30, 24))
	_nodPivot.position = Vector3(0, 1.6, -2.5)
	_nodPivot.rotation_degrees = Vector3(-12, 0, 0)
	add_child(_nodPivot)
	_nodCam.position.z = 10.0
	_nodPivot.add_child(_nodCam)

	# --- Dissolve: needs a noise texture - NoiseTexture2D generates one from FastNoiseLite.
	var resNoiseTex := NoiseTexture2D.new()
	resNoiseTex.noise = FastNoiseLite.new()
	resNoiseTex.seamless = true
	_resDissolveMat.shader = preload("res://demos/shaders/dissolve.gdshader")
	_resDissolveMat.set_shader_parameter(&"noise_tex", resNoiseTex)
	_mesh(SphereMesh.new(), Vector3(-4.5, 1.2, 0), _resDissolveMat)

	# --- Fresnel rim on a spinning torus. Rotator is a @tool node: it spins in the editor too.
	_resRimMat.shader = preload("res://demos/shaders/fresnel_rim.gdshader")
	var resTorus := TorusMesh.new()
	resTorus.inner_radius = 0.6
	resTorus.outer_radius = 1.1
	var nodRotator := Rotator.new()
	nodRotator.position = Vector3(-1.8, 1.2, 0)
	nodRotator.fltDegreesPerSecond = 60.0
	add_child(nodRotator)
	var nodMeshInstance3D := _mesh(resTorus, Vector3.ZERO, _resRimMat)
	nodMeshInstance3D.reparent(nodRotator, false)
	nodMeshInstance3D.rotation_degrees.x = 70

	# --- Anime: toon material with the outline as its next_pass.
	_resOutlineMat.shader = preload("res://demos/shaders/outline.gdshader")
	_build_toon_figure(Vector3(1.6, 0, 0.3))
	var resToonTorus := TorusMesh.new()
	resToonTorus.inner_radius = 0.25
	resToonTorus.outer_radius = 0.5
	var nodSpinner := Rotator.new()
	nodSpinner.position = Vector3(3.6, 1.0, 0.3)
	nodSpinner.intAxis = 0
	nodSpinner.fltDegreesPerSecond = 45.0
	add_child(nodSpinner)
	_mesh(resToonTorus, Vector3.ZERO, _toon_material(Color(0.4, 0.8, 0.55))).reparent(nodSpinner, false)

	# --- Interior mapping: a building facade with flat windows.
	_build_facade(Vector3(0, 0, -7))

	# --- Water far behind.
	_resWaterMat.shader = preload("res://demos/shaders/water_wave.gdshader")
	var resPlane := PlaneMesh.new()
	resPlane.size = Vector2(60, 30)
	resPlane.subdivide_width = 160
	resPlane.subdivide_depth = 80
	_mesh(resPlane, Vector3(0, -0.4, -28), _resWaterMat)

	_build_ui()
	DemoOverlay.set_help("RMB drag: orbit  Wheel: zoom.  Orbit sideways past the building: the rooms behind the flat windows have parallax.")


func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var vc2Relative := (resEvent as InputEventMouseMotion).relative
		_nodPivot.rotation.y -= vc2Relative.x * 0.005
		_nodPivot.rotation.x = clampf(_nodPivot.rotation.x - vc2Relative.y * 0.005, -1.2, 0.3)
	elif resEvent is InputEventMouseButton and resEvent.pressed:
		var intMouseButton := (resEvent as InputEventMouseButton).button_index
		if intMouseButton == MOUSE_BUTTON_WHEEL_UP:
			_nodCam.position.z = maxf(_nodCam.position.z - 0.8, 2.0)
		elif intMouseButton == MOUSE_BUTTON_WHEEL_DOWN:
			_nodCam.position.z = minf(_nodCam.position.z + 0.8, 30.0)


func _mesh(resMesh: Mesh, vc3Pos: Vector3, resMat: Material) -> MeshInstance3D:
	var nodMeshInstance3D := MeshInstance3D.new()
	nodMeshInstance3D.mesh = resMesh
	nodMeshInstance3D.material_override = resMat
	nodMeshInstance3D.position = vc3Pos
	add_child(nodMeshInstance3D)
	return nodMeshInstance3D


func _toon_material(colColor: Color) -> ShaderMaterial:
	var resMat := ShaderMaterial.new()
	resMat.shader = preload("res://demos/shaders/toon.gdshader")
	resMat.set_shader_parameter(&"albedo", colColor)
	resMat.next_pass = _resOutlineMat  # draws the outline shell after the toon pass
	_resToonMatArray.append(resMat)
	return resMat


## A little "character" made of primitives, all cel-shaded with outlines.
func _build_toon_figure(vc3Base: Vector3) -> void:
	var resBody := CapsuleMesh.new()
	resBody.radius = 0.35
	resBody.height = 1.2
	_mesh(resBody, vc3Base + Vector3(0, 0.8, 0), _toon_material(Color(0.95, 0.45, 0.4)))
	var resHead := SphereMesh.new()
	resHead.radius = 0.32
	resHead.height = 0.64
	_mesh(resHead, vc3Base + Vector3(0, 1.75, 0), _toon_material(Color(1.0, 0.85, 0.72)))
	var resHair := SphereMesh.new()
	resHair.radius = 0.34
	resHair.height = 0.45
	resHair.is_hemisphere = true
	_mesh(resHair, vc3Base + Vector3(0, 1.82, -0.02), _toon_material(Color(0.25, 0.3, 0.6)))
	for fltSide: float in [-1.0, 1.0]:
		var resArm := CapsuleMesh.new()
		resArm.radius = 0.1
		resArm.height = 0.8
		var nodMeshInstance3D := _mesh(resArm, vc3Base + Vector3(fltSide * 0.48, 0.95, 0), _toon_material(Color(1.0, 0.85, 0.72)))
		nodMeshInstance3D.rotation_degrees.z = fltSide * 12.0


func _build_facade(vc3Pos: Vector3) -> void:
	var fltWidth := 12.0
	var fltHeight := 6.0
	# The wall is a box; window quads sit 1 cm in front of its face.
	LevelBuilder.add_box(self, vc3Pos + Vector3(0, fltHeight / 2.0, -0.25), Vector3(fltWidth, fltHeight, 0.5), Color.WHITE,
		LevelBuilder.material(Color(0.62, 0.42, 0.36)))
	# Ground floor: three separate windows, one room each.
	for intCol in 3:
		_add_window(vc3Pos + Vector3(-3.6 + intCol * 3.6, 1.6, 0.01), Vector2(2.4, 1.8), Vector2.ONE, intCol * 13.0)
	# Upper floor: ONE wide quad split into 4 rooms by the `rooms` uniform.
	_add_window(vc3Pos + Vector3(0, 4.2, 0.01), Vector2(10.8, 1.8), Vector2(4, 1), 99.0)


func _add_window(vc3Pos: Vector3, vc2Size: Vector2, vc2RoomCount: Vector2, fltSeedValue: float) -> void:
	var resQuad := QuadMesh.new()
	resQuad.size = vc2Size
	var resMat := ShaderMaterial.new()
	resMat.shader = preload("res://demos/shaders/interior_mapping.gdshader")
	resMat.set_shader_parameter(&"window_size", vc2Size)  # must match the QuadMesh size
	resMat.set_shader_parameter(&"rooms", vc2RoomCount)
	resMat.set_shader_parameter(&"seed", fltSeedValue)
	resMat.set_shader_parameter(&"room_depth", 3.0)
	_resWindowMatArray.append(resMat)
	_mesh(resQuad, vc3Pos, resMat)


func _build_ui() -> void:
	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodScroll := ScrollContainer.new()
	nodScroll.position = Vector2(12, 80)
	nodScroll.size = Vector2(280, 620)
	nodUi.add_child(nodScroll)
	var nodVBoxContainer := VBoxContainer.new()
	nodVBoxContainer.custom_minimum_size.x = 260
	nodScroll.add_child(nodVBoxContainer)
	_slider(nodVBoxContainer, "Dissolve amount", [_resDissolveMat], &"amount", 0.0, 1.0, 0.0)
	var nodPlay := Button.new()
	nodPlay.text = "Dissolve (Tween)"
	nodPlay.pressed.connect(func() -> void:
		var objTween := create_tween()
		objTween.tween_method(func(fltX: float) -> void: _resDissolveMat.set_shader_parameter(&"amount", fltX), 0.0, 1.0, 1.5)
		objTween.tween_interval(0.4)
		objTween.tween_method(func(fltX: float) -> void: _resDissolveMat.set_shader_parameter(&"amount", fltX), 1.0, 0.0, 1.0))
	nodVBoxContainer.add_child(nodPlay)
	_slider(nodVBoxContainer, "Rim power", [_resRimMat], &"rim_power", 0.5, 8.0, 3.0)
	_slider(nodVBoxContainer, "Toon bands", _resToonMatArray, &"bands", 1.0, 5.0, 2.0, 1.0)
	_slider(nodVBoxContainer, "Outline width (px)", [_resOutlineMat], &"width_pixels", 0.0, 10.0, 3.0)
	_slider(nodVBoxContainer, "Room depth", _resWindowMatArray, &"room_depth", 0.5, 8.0, 3.0)
	_slider(nodVBoxContainer, "Rooms lit", _resWindowMatArray, &"lights_on", 0.0, 1.0, 0.7)
	_slider(nodVBoxContainer, "Glass reflection", _resWindowMatArray, &"glass_reflection", 0.0, 1.0, 0.35)
	_slider(nodVBoxContainer, "Wave height", [_resWaterMat], &"wave_height", 0.0, 2.0, 0.4)


func _slider(nodParent: Node, strLabel: String, objMatArray: Array, strParam: StringName, fltLo: float, fltHi: float, fltValue: float, fltStep := 0.01) -> void:
	var nodLabel := Label.new()
	nodLabel.text = strLabel
	nodParent.add_child(nodLabel)
	var nodHSlider := HSlider.new()
	nodHSlider.min_value = fltLo
	nodHSlider.max_value = fltHi
	nodHSlider.step = fltStep
	nodHSlider.value = fltValue
	nodHSlider.value_changed.connect(func(fltX: float) -> void:
		for resShaderMaterial: ShaderMaterial in objMatArray:
			# int uniforms (bands) need an int, everything else a float.
			resShaderMaterial.set_shader_parameter(strParam, int(fltX) if fltStep >= 1.0 else fltX))
	nodParent.add_child(nodHSlider)
