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

var _dissolve_mat := ShaderMaterial.new()
var _rim_mat := ShaderMaterial.new()
var _water_mat := ShaderMaterial.new()
var _toon_mats: Array[ShaderMaterial] = []
var _outline_mat := ShaderMaterial.new()
var _window_mats: Array[ShaderMaterial] = []

var _pivot := Node3D.new()
var _cam := Camera3D.new()


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(30, 24))
	_pivot.position = Vector3(0, 1.6, -2.5)
	_pivot.rotation_degrees = Vector3(-12, 0, 0)
	add_child(_pivot)
	_cam.position.z = 10.0
	_pivot.add_child(_cam)

	# --- Dissolve: needs a noise texture - NoiseTexture2D generates one from FastNoiseLite.
	var noise_tex := NoiseTexture2D.new()
	noise_tex.noise = FastNoiseLite.new()
	noise_tex.seamless = true
	_dissolve_mat.shader = preload("res://demos/shaders/dissolve.gdshader")
	_dissolve_mat.set_shader_parameter(&"noise_tex", noise_tex)
	_mesh(SphereMesh.new(), Vector3(-4.5, 1.2, 0), _dissolve_mat)

	# --- Fresnel rim on a spinning torus. Rotator is a @tool node: it spins in the editor too.
	_rim_mat.shader = preload("res://demos/shaders/fresnel_rim.gdshader")
	var torus := TorusMesh.new()
	torus.inner_radius = 0.6
	torus.outer_radius = 1.1
	var rotator := Rotator.new()
	rotator.position = Vector3(-1.8, 1.2, 0)
	rotator.degrees_per_second = 60.0
	add_child(rotator)
	var t := _mesh(torus, Vector3.ZERO, _rim_mat)
	t.reparent(rotator, false)
	t.rotation_degrees.x = 70

	# --- Anime: toon material with the outline as its next_pass.
	_outline_mat.shader = preload("res://demos/shaders/outline.gdshader")
	_build_toon_figure(Vector3(1.6, 0, 0.3))
	var toon_torus := TorusMesh.new()
	toon_torus.inner_radius = 0.25
	toon_torus.outer_radius = 0.5
	var spinner := Rotator.new()
	spinner.position = Vector3(3.6, 1.0, 0.3)
	spinner.axis = 0
	spinner.degrees_per_second = 45.0
	add_child(spinner)
	_mesh(toon_torus, Vector3.ZERO, _toon_material(Color(0.4, 0.8, 0.55))).reparent(spinner, false)

	# --- Interior mapping: a building facade with flat windows.
	_build_facade(Vector3(0, 0, -7))

	# --- Water far behind.
	_water_mat.shader = preload("res://demos/shaders/water_wave.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 30)
	plane.subdivide_width = 160
	plane.subdivide_depth = 80
	_mesh(plane, Vector3(0, -0.4, -28), _water_mat)

	_build_ui()
	DemoOverlay.set_help("RMB drag: orbit  Wheel: zoom.  Orbit sideways past the building: the rooms behind the flat windows have parallax.")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var r := (event as InputEventMouseMotion).relative
		_pivot.rotation.y -= r.x * 0.005
		_pivot.rotation.x = clampf(_pivot.rotation.x - r.y * 0.005, -1.2, 0.3)
	elif event is InputEventMouseButton and event.pressed:
		var b := (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP:
			_cam.position.z = maxf(_cam.position.z - 0.8, 2.0)
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			_cam.position.z = minf(_cam.position.z + 0.8, 30.0)


func _mesh(m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _toon_material(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://demos/shaders/toon.gdshader")
	mat.set_shader_parameter(&"albedo", color)
	mat.next_pass = _outline_mat  # draws the outline shell after the toon pass
	_toon_mats.append(mat)
	return mat


## A little "character" made of primitives, all cel-shaded with outlines.
func _build_toon_figure(base: Vector3) -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.35
	body.height = 1.2
	_mesh(body, base + Vector3(0, 0.8, 0), _toon_material(Color(0.95, 0.45, 0.4)))
	var head := SphereMesh.new()
	head.radius = 0.32
	head.height = 0.64
	_mesh(head, base + Vector3(0, 1.75, 0), _toon_material(Color(1.0, 0.85, 0.72)))
	var hair := SphereMesh.new()
	hair.radius = 0.34
	hair.height = 0.45
	hair.is_hemisphere = true
	_mesh(hair, base + Vector3(0, 1.82, -0.02), _toon_material(Color(0.25, 0.3, 0.6)))
	for side in [-1.0, 1.0]:
		var arm := CapsuleMesh.new()
		arm.radius = 0.1
		arm.height = 0.8
		var a := _mesh(arm, base + Vector3(side * 0.48, 0.95, 0), _toon_material(Color(1.0, 0.85, 0.72)))
		a.rotation_degrees.z = side * 12.0


func _build_facade(pos: Vector3) -> void:
	var w := 12.0
	var h := 6.0
	# The wall is a box; window quads sit 1 cm in front of its face.
	LevelBuilder.add_box(self, pos + Vector3(0, h / 2.0, -0.25), Vector3(w, h, 0.5), Color.WHITE,
		LevelBuilder.material(Color(0.62, 0.42, 0.36)))
	# Ground floor: three separate windows, one room each.
	for col in 3:
		_add_window(pos + Vector3(-3.6 + col * 3.6, 1.6, 0.01), Vector2(2.4, 1.8), Vector2.ONE, col * 13.0)
	# Upper floor: ONE wide quad split into 4 rooms by the `rooms` uniform.
	_add_window(pos + Vector3(0, 4.2, 0.01), Vector2(10.8, 1.8), Vector2(4, 1), 99.0)


func _add_window(pos: Vector3, size: Vector2, room_count: Vector2, seed_value: float) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://demos/shaders/interior_mapping.gdshader")
	mat.set_shader_parameter(&"window_size", size)  # must match the QuadMesh size
	mat.set_shader_parameter(&"rooms", room_count)
	mat.set_shader_parameter(&"seed", seed_value)
	mat.set_shader_parameter(&"room_depth", 3.0)
	_window_mats.append(mat)
	_mesh(quad, pos, mat)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 80)
	scroll.size = Vector2(280, 620)
	ui.add_child(scroll)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 260
	scroll.add_child(v)
	_slider(v, "Dissolve amount", [_dissolve_mat], &"amount", 0.0, 1.0, 0.0)
	var play := Button.new()
	play.text = "Dissolve (Tween)"
	play.pressed.connect(func() -> void:
		var tw := create_tween()
		tw.tween_method(func(x: float) -> void: _dissolve_mat.set_shader_parameter(&"amount", x), 0.0, 1.0, 1.5)
		tw.tween_interval(0.4)
		tw.tween_method(func(x: float) -> void: _dissolve_mat.set_shader_parameter(&"amount", x), 1.0, 0.0, 1.0))
	v.add_child(play)
	_slider(v, "Rim power", [_rim_mat], &"rim_power", 0.5, 8.0, 3.0)
	_slider(v, "Toon bands", _toon_mats, &"bands", 1.0, 5.0, 2.0, 1.0)
	_slider(v, "Outline width (px)", [_outline_mat], &"width_pixels", 0.0, 10.0, 3.0)
	_slider(v, "Room depth", _window_mats, &"room_depth", 0.5, 8.0, 3.0)
	_slider(v, "Rooms lit", _window_mats, &"lights_on", 0.0, 1.0, 0.7)
	_slider(v, "Glass reflection", _window_mats, &"glass_reflection", 0.0, 1.0, 0.35)
	_slider(v, "Wave height", [_water_mat], &"wave_height", 0.0, 2.0, 0.4)


func _slider(parent: Node, label: String, mats: Array, param: StringName, lo: float, hi: float, value: float, step := 0.01) -> void:
	var l := Label.new()
	l.text = label
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.value_changed.connect(func(x: float) -> void:
		for m: ShaderMaterial in mats:
			# int uniforms (bands) need an int, everything else a float.
			m.set_shader_parameter(param, int(x) if step >= 1.0 else x))
	parent.add_child(s)
