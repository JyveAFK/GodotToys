extends Node3D
## Procedural geometry demo: noise terrain (SurfaceTool), a water plane, and
## a hand-built ArrayMesh (a faceted gem) to show the raw-arrays API.
## Drag with the right mouse button to orbit; wheel to zoom.

var _terrain := TerrainGenerator.new()
var _info := Label.new()
var _cam_pivot := Node3D.new()
var _cam := Camera3D.new()
var _gem: MeshInstance3D


func _ready() -> void:
	LevelBuilder.add_environment(self)
	add_child(_terrain)
	_terrain.generated.connect(func(verts: int, ms: int) -> void:
		_info.text = "%d vertices, %d trees, generated in %d ms" % [verts, _terrain._trees.multimesh.instance_count, ms])
	_terrain.generate()

	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(_terrain.size, _terrain.size)
	water.mesh = plane
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.2, 0.45, 0.7, 0.7)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.1
	water.material_override = wm
	water.position.y = _terrain.height * _terrain.water_level * 0.85
	add_child(water)

	_gem = MeshInstance3D.new()
	_gem.mesh = build_gem_mesh(8, 1.2, 1.0, 2.0)
	_gem.position = Vector3(0, _terrain.height + 4, 0)
	add_child(_gem)

	add_child(_cam_pivot)
	_cam_pivot.rotation_degrees = Vector3(-35, 30, 0)
	_cam_pivot.add_child(_cam)
	_cam.position.z = 70
	_build_ui()
	DemoOverlay.set_help("Change the sliders and press Generate. RMB drag: orbit  Wheel: zoom")


func _process(delta: float) -> void:
	_gem.rotate_y(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var r := (event as InputEventMouseMotion).relative
		_cam_pivot.rotation.y -= r.x * 0.005
		_cam_pivot.rotation.x = clampf(_cam_pivot.rotation.x - r.y * 0.005, -1.5, -0.1)
	elif event is InputEventMouseButton and event.pressed:
		var b := (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP:
			_cam.position.z = maxf(_cam.position.z - 4, 10)
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			_cam.position.z = minf(_cam.position.z + 4, 200)


## ArrayMesh from raw arrays: each face gets its own vertices so it can have
## a flat normal (shared vertices would smooth the facets away).
static func build_gem_mesh(sides: int, radius: float, top_h: float, bottom_h: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var top := Vector3(0, top_h, 0)
	var bottom := Vector3(0, -bottom_h, 0)
	for i in sides:
		var a := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / sides) * radius
		var b := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 1) / sides) * radius
		var c := Color.from_hsv(float(i) / sides, 0.5, 1.0)
		# Godot uses clockwise winding for front faces.
		for tri in [[top, b, a], [bottom, a, b]]:
			var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
			for v: Vector3 in tri:
				verts.append(v)
				normals.append(n)
				colors.append(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.6
	mat.roughness = 0.15
	mesh.surface_set_material(0, mat)
	return mesh


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var panel := VBoxContainer.new()
	panel.position = Vector2(12, 80)
	panel.custom_minimum_size.x = 280
	ui.add_child(panel)
	_slider(panel, "Seed", 1, 999, 1, _terrain.noise_seed, func(v: float) -> void: _terrain.noise_seed = int(v))
	_slider(panel, "Frequency", 0.005, 0.08, 0.001, _terrain.frequency, func(v: float) -> void: _terrain.frequency = v)
	_slider(panel, "Height", 1, 30, 0.5, _terrain.height, func(v: float) -> void: _terrain.height = v)
	_slider(panel, "Octaves", 1, 8, 1, _terrain.octaves, func(v: float) -> void: _terrain.octaves = int(v))
	_slider(panel, "Resolution", 16, 256, 16, _terrain.resolution, func(v: float) -> void: _terrain.resolution = int(v))
	_slider(panel, "Trees", 0, 5000, 100, _terrain.tree_count, func(v: float) -> void: _terrain.tree_count = int(v))
	var gen := Button.new()
	gen.text = "Generate"
	gen.pressed.connect(_terrain.generate)
	panel.add_child(gen)
	panel.add_child(_info)


func _slider(parent: Node, label: String, lo: float, hi: float, step: float, value: float, cb: Callable) -> void:
	var l := Label.new()
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	l.text = "%s: %s" % [label, value]
	s.value_changed.connect(func(v: float) -> void:
		l.text = "%s: %s" % [label, v]
		cb.call(v))
	parent.add_child(s)
