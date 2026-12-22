class_name LevelBuilder
## Static helpers that build simple test geometry in code, so the demos need
## no imported art. In a real game you'd build levels in the editor; these
## are also a reference for creating nodes, meshes, shapes and materials from
## script.
##
##   LevelBuilder.add_environment(self)
##   LevelBuilder.add_floor(self, Vector2(60, 60))
##   LevelBuilder.add_box(self, Vector3(0, 1, -5), Vector3(2, 2, 2), Color.ORANGE)

static var _dicMaterialCache := {}


## WorldEnvironment with a procedural sky + a shadow-casting sun.
static func add_environment(nodParent: Node, bolWithSun := true) -> WorldEnvironment:
	var resSkyMat := ProceduralSkyMaterial.new()
	resSkyMat.sky_top_color = Color(0.32, 0.5, 0.82)
	resSkyMat.sky_horizon_color = Color(0.7, 0.78, 0.88)
	resSkyMat.ground_horizon_color = Color(0.6, 0.62, 0.6)
	var resSky := Sky.new()
	resSky.sky_material = resSkyMat
	var resEnv := Environment.new()
	resEnv.background_mode = Environment.BG_SKY
	resEnv.sky = resSky
	resEnv.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	resEnv.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	resEnv.ssao_enabled = true
	var nodWorldEnvironment := WorldEnvironment.new()
	nodWorldEnvironment.name = "WorldEnvironment"
	nodWorldEnvironment.environment = resEnv
	nodParent.add_child(nodWorldEnvironment)
	if bolWithSun:
		var nodSun := DirectionalLight3D.new()
		nodSun.name = "Sun"
		nodSun.shadow_enabled = true
		nodSun.rotation_degrees = Vector3(-50, -30, 0)
		nodParent.add_child(nodSun)
	return nodWorldEnvironment


static func material(colColor: Color, fltRoughness := 0.8) -> StandardMaterial3D:
	var objCacheKeyArray := [colColor, fltRoughness]
	if not _dicMaterialCache.has(objCacheKeyArray):
		var resStandardMaterial3D := StandardMaterial3D.new()
		resStandardMaterial3D.albedo_color = colColor
		resStandardMaterial3D.roughness = fltRoughness
		_dicMaterialCache[objCacheKeyArray] = resStandardMaterial3D
	return _dicMaterialCache[objCacheKeyArray]


## Checkerboard material, handy for judging movement speed.
static func grid_material(colColorA := Color(0.35, 0.37, 0.4), colColorB := Color(0.3, 0.32, 0.35), fltUvScale := 1.0) -> StandardMaterial3D:
	var resImg := Image.create(2, 2, false, Image.FORMAT_RGB8)
	resImg.set_pixel(0, 0, colColorA)
	resImg.set_pixel(1, 1, colColorA)
	resImg.set_pixel(1, 0, colColorB)
	resImg.set_pixel(0, 1, colColorB)
	var resStandardMaterial3D := StandardMaterial3D.new()
	resStandardMaterial3D.albedo_texture = ImageTexture.create_from_image(resImg)
	resStandardMaterial3D.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	resStandardMaterial3D.uv1_triplanar = true
	resStandardMaterial3D.uv1_world_triplanar = true
	resStandardMaterial3D.uv1_scale = Vector3.ONE * 0.25 * fltUvScale
	return resStandardMaterial3D


static func add_floor(nodParent: Node, vc2Size := Vector2(80, 80), resMat: Material = null) -> StaticBody3D:
	return add_box(nodParent, Vector3(0, -0.5, 0), Vector3(vc2Size.x, 1, vc2Size.y), Color.WHITE,
		resMat if resMat else grid_material())


## Static box with collision. Pass `mat` to override the colour material.
static func add_box(nodParent: Node, vc3Pos: Vector3, vc3Size: Vector3, colColor := Color.GRAY,
		mat: Material = null, vc3RotationDeg := Vector3.ZERO) -> StaticBody3D:
	var nodBody := StaticBody3D.new()
	nodBody.collision_layer = Layers.WORLD
	nodBody.position = vc3Pos
	nodBody.rotation_degrees = vc3RotationDeg
	var resMesh := BoxMesh.new()
	resMesh.size = vc3Size
	var nodMeshInstance3D := MeshInstance3D.new()
	nodMeshInstance3D.mesh = resMesh
	nodMeshInstance3D.material_override = mat if mat else material(colColor)
	var resShape := BoxShape3D.new()
	resShape.size = vc3Size
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	nodBody.add_child(nodMeshInstance3D)
	nodBody.add_child(nodCollisionShape3D)
	nodParent.add_child(nodBody)
	return nodBody


## A sloped box. `fltAngleDeg` tilts around X.
static func add_ramp(nodParent: Node, vc3Pos: Vector3, vc3Size: Vector3, fltAngleDeg: float, colColor := Color(0.5, 0.45, 0.4)) -> StaticBody3D:
	return add_box(nodParent, vc3Pos, vc3Size, colColor, null, Vector3(fltAngleDeg, 0, 0))


static func add_rigid_box(nodParent: Node, vc3Pos: Vector3, vc3Size := Vector3.ONE, colColor := Color(0.8, 0.5, 0.2), fltMass := 1.0) -> RigidBody3D:
	var nodBody := RigidBody3D.new()
	nodBody.mass = fltMass
	nodBody.position = vc3Pos
	nodBody.collision_layer = Layers.WORLD
	nodBody.collision_mask = Layers.WORLD | Layers.PLAYER | Layers.ENEMY
	var resMesh := BoxMesh.new()
	resMesh.size = vc3Size
	var nodMeshInstance3D := MeshInstance3D.new()
	nodMeshInstance3D.mesh = resMesh
	nodMeshInstance3D.material_override = material(colColor)
	var resShape := BoxShape3D.new()
	resShape.size = vc3Size
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	nodBody.add_child(nodMeshInstance3D)
	nodBody.add_child(nodCollisionShape3D)
	nodParent.add_child(nodBody)
	return nodBody


## Some stairs, walls and ramps for testing character controllers.
static func add_test_course(nodParent: Node) -> void:
	for intIndex in 6:  # stairs, 0.25 m steps
		add_box(nodParent, Vector3(6, 0.125 + intIndex * 0.25, -4 - intIndex * 0.6), Vector3(3, 0.25 + intIndex * 0.5, 0.6), Color(0.55, 0.55, 0.6))
	add_ramp(nodParent, Vector3(-6, 1.0, -6), Vector3(3, 0.3, 8), 15.0)
	add_ramp(nodParent, Vector3(-11, 1.8, -6), Vector3(3, 0.3, 8), 40.0, Color(0.6, 0.35, 0.3))  # too steep to walk
	add_box(nodParent, Vector3(0, 1.5, -12), Vector3(12, 3, 1), Color(0.45, 0.5, 0.55))  # wall
	add_box(nodParent, Vector3(2, 0.5, -8), Vector3(2, 1, 2), Color(0.4, 0.55, 0.45))  # jumpable block
	add_box(nodParent, Vector3(-2, 2.3, -8), Vector3(3, 0.2, 3), Color(0.4, 0.45, 0.6))  # low ceiling to crouch under
	add_box(nodParent, Vector3(-3.4, 1.1, -8), Vector3(0.2, 2.2, 3), Color(0.4, 0.45, 0.6))
	add_box(nodParent, Vector3(-0.6, 1.1, -8), Vector3(0.2, 2.2, 3), Color(0.4, 0.45, 0.6))
	for intIndex in 4:
		add_rigid_box(nodParent, Vector3(3 + intIndex * 1.2, 0.5, 3), Vector3(0.8, 0.8, 0.8))


# --- 2D ------------------------------------------------------------------


## StaticBody2D rectangle with a visible Polygon2D. `objRect` is in pixels.
static func add_rect_2d(nodParent: Node, objRect: Rect2, colColor := Color(0.35, 0.4, 0.45), bolOneWay := false) -> StaticBody2D:
	var nodBody := StaticBody2D.new()
	nodBody.collision_layer = Layers.WORLD
	nodBody.position = objRect.get_center()
	var resShape := RectangleShape2D.new()
	resShape.size = objRect.size
	var nodCollisionShape2D := CollisionShape2D.new()
	nodCollisionShape2D.shape = resShape
	nodCollisionShape2D.one_way_collision = bolOneWay
	nodBody.add_child(nodCollisionShape2D)
	nodBody.add_child(make_rect_polygon(objRect.size, colColor))
	nodParent.add_child(nodBody)
	return nodBody


## Centered rectangle Polygon2D, used as placeholder art everywhere.
static func make_rect_polygon(vc2Size: Vector2, colColor: Color) -> Polygon2D:
	var nodPoly := Polygon2D.new()
	var vc2HalfSize := vc2Size / 2.0
	nodPoly.polygon = PackedVector2Array([Vector2(-vc2HalfSize.x, -vc2HalfSize.y), Vector2(vc2HalfSize.x, -vc2HalfSize.y), Vector2(vc2HalfSize.x, vc2HalfSize.y), Vector2(-vc2HalfSize.x, vc2HalfSize.y)])
	nodPoly.color = colColor
	return nodPoly


static func make_circle_polygon(fltRadius: float, colColor: Color, intPoints := 24) -> Polygon2D:
	var nodPoly := Polygon2D.new()
	var vc2PtsArray := PackedVector2Array()
	for intIndex in intPoints:
		vc2PtsArray.append(Vector2.from_angle(TAU * intIndex / intPoints) * fltRadius)
	nodPoly.polygon = vc2PtsArray
	nodPoly.color = colColor
	return nodPoly
