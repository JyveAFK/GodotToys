class_name LevelBuilder
## Static helpers that build simple test geometry in code, so the demos need
## no imported art. In a real game you'd build levels in the editor; these
## are also a reference for creating nodes, meshes, shapes and materials from
## script.
##
##   LevelBuilder.add_environment(self)
##   LevelBuilder.add_floor(self, Vector2(60, 60))
##   LevelBuilder.add_box(self, Vector3(0, 1, -5), Vector3(2, 2, 2), Color.ORANGE)

static var _material_cache := {}


## WorldEnvironment with a procedural sky + a shadow-casting sun.
static func add_environment(parent: Node, with_sun := true) -> WorldEnvironment:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.5, 0.82)
	sky_mat.sky_horizon_color = Color(0.7, 0.78, 0.88)
	sky_mat.ground_horizon_color = Color(0.6, 0.62, 0.6)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	parent.add_child(we)
	if with_sun:
		var sun := DirectionalLight3D.new()
		sun.name = "Sun"
		sun.shadow_enabled = true
		sun.rotation_degrees = Vector3(-50, -30, 0)
		parent.add_child(sun)
	return we


static func material(color: Color, roughness := 0.8) -> StandardMaterial3D:
	var key := [color, roughness]
	if not _material_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		_material_cache[key] = m
	return _material_cache[key]


## Checkerboard material, handy for judging movement speed.
static func grid_material(color_a := Color(0.35, 0.37, 0.4), color_b := Color(0.3, 0.32, 0.35), uv_scale := 1.0) -> StandardMaterial3D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, color_a)
	img.set_pixel(1, 1, color_a)
	img.set_pixel(1, 0, color_b)
	img.set_pixel(0, 1, color_b)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.25 * uv_scale
	return m


static func add_floor(parent: Node, size := Vector2(80, 80), mat: Material = null) -> StaticBody3D:
	return add_box(parent, Vector3(0, -0.5, 0), Vector3(size.x, 1, size.y), Color.WHITE,
		mat if mat else grid_material())


## Static box with collision. Pass `mat` to override the colour material.
static func add_box(parent: Node, pos: Vector3, size: Vector3, color := Color.GRAY,
		mat: Material = null, rotation_deg := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.position = pos
	body.rotation_degrees = rotation_deg
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat if mat else material(color)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(mi)
	body.add_child(cs)
	parent.add_child(body)
	return body


## A sloped box. `angle_deg` tilts around X.
static func add_ramp(parent: Node, pos: Vector3, size: Vector3, angle_deg: float, color := Color(0.5, 0.45, 0.4)) -> StaticBody3D:
	return add_box(parent, pos, size, color, null, Vector3(angle_deg, 0, 0))


static func add_rigid_box(parent: Node, pos: Vector3, size := Vector3.ONE, color := Color(0.8, 0.5, 0.2), mass := 1.0) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.mass = mass
	body.position = pos
	body.collision_layer = Layers.WORLD
	body.collision_mask = Layers.WORLD | Layers.PLAYER | Layers.ENEMY
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material(color)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(mi)
	body.add_child(cs)
	parent.add_child(body)
	return body


## Some stairs, walls and ramps for testing character controllers.
static func add_test_course(parent: Node) -> void:
	for i in 6:  # stairs, 0.25 m steps
		add_box(parent, Vector3(6, 0.125 + i * 0.25, -4 - i * 0.6), Vector3(3, 0.25 + i * 0.5, 0.6), Color(0.55, 0.55, 0.6))
	add_ramp(parent, Vector3(-6, 1.0, -6), Vector3(3, 0.3, 8), 15.0)
	add_ramp(parent, Vector3(-11, 1.8, -6), Vector3(3, 0.3, 8), 40.0, Color(0.6, 0.35, 0.3))  # too steep to walk
	add_box(parent, Vector3(0, 1.5, -12), Vector3(12, 3, 1), Color(0.45, 0.5, 0.55))  # wall
	add_box(parent, Vector3(2, 0.5, -8), Vector3(2, 1, 2), Color(0.4, 0.55, 0.45))  # jumpable block
	add_box(parent, Vector3(-2, 2.3, -8), Vector3(3, 0.2, 3), Color(0.4, 0.45, 0.6))  # low ceiling to crouch under
	add_box(parent, Vector3(-3.4, 1.1, -8), Vector3(0.2, 2.2, 3), Color(0.4, 0.45, 0.6))
	add_box(parent, Vector3(-0.6, 1.1, -8), Vector3(0.2, 2.2, 3), Color(0.4, 0.45, 0.6))
	for i in 4:
		add_rigid_box(parent, Vector3(3 + i * 1.2, 0.5, 3), Vector3(0.8, 0.8, 0.8))


# --- 2D ------------------------------------------------------------------


## StaticBody2D rectangle with a visible Polygon2D. `rect` is in pixels.
static func add_rect_2d(parent: Node, rect: Rect2, color := Color(0.35, 0.4, 0.45), one_way := false) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = Layers.WORLD
	body.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.one_way_collision = one_way
	body.add_child(cs)
	body.add_child(make_rect_polygon(rect.size, color))
	parent.add_child(body)
	return body


## Centered rectangle Polygon2D, used as placeholder art everywhere.
static func make_rect_polygon(size: Vector2, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	var h := size / 2.0
	poly.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	poly.color = color
	return poly


static func make_circle_polygon(radius: float, color: Color, points := 24) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in points:
		pts.append(Vector2.from_angle(TAU * i / points) * radius)
	poly.polygon = pts
	poly.color = color
	return poly
