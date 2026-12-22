class_name PartCatalog
## Every kind of ship part, as data, plus builders for their placeholder
## meshes (simple guns made of primitives - swap in your own .glb scenes by
## returning `load("res://...").instantiate()` from build_visual()).
##
## category: which mount points may take it (MountPoint.strCategoryArray)
## size:     1 = small, 2 = large. A part fits mounts with max_size >= size.

const PARTS := {
	&"cannon":       {"name": "Cannon",        "category": "weapon",  "size": 1, "color": Color(0.7, 0.72, 0.78)},
	&"twin_gun":     {"name": "Twin gun",      "category": "weapon",  "size": 1, "color": Color(0.55, 0.6, 0.5)},
	&"missile_pod":  {"name": "Missile pod",   "category": "weapon",  "size": 2, "color": Color(0.75, 0.35, 0.3)},
	&"heavy_turret": {"name": "Heavy turret",  "category": "weapon",  "size": 2, "color": Color(0.45, 0.5, 0.62)},
	&"engine":       {"name": "Engine",        "category": "engine",  "size": 2, "color": Color(0.35, 0.36, 0.4)},
	&"radar":        {"name": "Radar dish",    "category": "utility", "size": 1, "color": Color(0.85, 0.85, 0.8)},
	&"shield_gen":   {"name": "Shield gen.",   "category": "utility", "size": 1, "color": Color(0.3, 0.7, 1.0)},
}


static func get_info(strPartType: StringName) -> Dictionary:
	return PARTS.get(strPartType, {})


static func size_name(intSize: int) -> String:
	return "large" if intSize >= 2 else "small"


## Builds the visual. Every part's forward (the way guns point) is -Z.
static func build_visual(strPartType: StringName) -> Node3D:
	var dicInfo := get_info(strPartType)
	var colColor: Color = dicInfo.get("color", Color.MAGENTA)
	var nodRoot := Node3D.new()
	match strPartType:
		&"cannon":
			_add(nodRoot, _cyl(0.35, 0.4, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, colColor)
			_add(nodRoot, _box(Vector3(0.45, 0.3, 0.55)), Vector3(0, 0.45, 0), Vector3.ZERO, colColor)
			_add(nodRoot, _cyl(0.07, 0.08, 1.1), Vector3(0, 0.5, -0.75), Vector3(90, 0, 0), colColor.darkened(0.3))
		&"twin_gun":
			_add(nodRoot, _cyl(0.35, 0.4, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, colColor)
			_add(nodRoot, _box(Vector3(0.6, 0.3, 0.5)), Vector3(0, 0.45, 0), Vector3.ZERO, colColor)
			for fltX: float in [-0.15, 0.15]:
				_add(nodRoot, _cyl(0.05, 0.05, 0.9), Vector3(fltX, 0.48, -0.65), Vector3(90, 0, 0), colColor.darkened(0.35))
		&"missile_pod":
			_add(nodRoot, _cyl(0.55, 0.6, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, colColor.darkened(0.2))
			_add(nodRoot, _box(Vector3(1.1, 0.8, 1.0)), Vector3(0, 0.75, 0), Vector3(-10, 0, 0), colColor)
			for intX in 3:
				for intY in 2:
					_add(nodRoot, _cyl(0.12, 0.12, 0.1), Vector3(-0.35 + intX * 0.35, 0.6 + intY * 0.32, -0.55), Vector3(80, 0, 0), Color(0.15, 0.15, 0.15))
		&"heavy_turret":
			_add(nodRoot, _cyl(0.7, 0.8, 0.35), Vector3(0, 0.17, 0), Vector3.ZERO, colColor.darkened(0.2))
			var resDome := SphereMesh.new()
			resDome.radius = 0.7
			resDome.height = 0.7
			resDome.is_hemisphere = true
			_add(nodRoot, resDome, Vector3(0, 0.35, 0), Vector3.ZERO, colColor)
			for fltX: float in [-0.2, 0.2]:
				_add(nodRoot, _cyl(0.09, 0.11, 1.8), Vector3(fltX, 0.6, -1.1), Vector3(90, 0, 0), colColor.darkened(0.4))
		&"engine":
			_add(nodRoot, _box(Vector3(1.1, 0.9, 0.6)), Vector3(0, 0.45, 0.1), Vector3.ZERO, colColor)
			_add(nodRoot, _cyl(0.55, 0.4, 0.9), Vector3(0, 0.5, -0.5), Vector3(90, 0, 0), colColor.darkened(0.2))
			var resGlow := StandardMaterial3D.new()
			resGlow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			resGlow.albedo_color = Color(0.4, 0.8, 1.0)
			var nodMeshInstance3D := _add(nodRoot, _cyl(0.38, 0.38, 0.05), Vector3(0, 0.5, -0.96), Vector3(90, 0, 0), colColor)
			nodMeshInstance3D.material_override = resGlow
		&"radar":
			_add(nodRoot, _cyl(0.08, 0.1, 0.7), Vector3(0, 0.35, 0), Vector3.ZERO, colColor.darkened(0.3))
			var nodDish := Rotator.new()  # spins in game and in the editor
			nodDish.fltDegreesPerSecond = 90.0
			nodDish.position = Vector3(0, 0.75, 0)
			nodRoot.add_child(nodDish)
			_add(nodDish, _cyl(0.5, 0.15, 0.15), Vector3(0, 0, -0.1), Vector3(70, 0, 0), colColor)
		&"shield_gen":
			_add(nodRoot, _cyl(0.3, 0.35, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, Color(0.3, 0.32, 0.36))
			var resOrb := SphereMesh.new()
			resOrb.radius = 0.28
			resOrb.height = 0.56
			var nodMeshInstance3D := _add(nodRoot, resOrb, Vector3(0, 0.55, 0), Vector3.ZERO, colColor)
			var resMat := StandardMaterial3D.new()
			resMat.albedo_color = colColor
			resMat.emission_enabled = true
			resMat.emission = colColor
			nodMeshInstance3D.material_override = resMat
		_:
			_add(nodRoot, _box(Vector3(0.5, 0.5, 0.5)), Vector3(0, 0.25, 0), Vector3.ZERO, Color.MAGENTA)
	return nodRoot


static func _add(nodParent: Node3D, resMesh: Mesh, vc3Pos: Vector3, vc3RotDeg: Vector3, colColor: Color) -> MeshInstance3D:
	var nodMeshInstance3D := MeshInstance3D.new()
	nodMeshInstance3D.mesh = resMesh
	nodMeshInstance3D.position = vc3Pos
	nodMeshInstance3D.rotation_degrees = vc3RotDeg
	nodMeshInstance3D.material_override = LevelBuilder.material(colColor, 0.5)
	nodParent.add_child(nodMeshInstance3D)
	return nodMeshInstance3D


static func _box(vc3Size: Vector3) -> BoxMesh:
	var resBoxMesh := BoxMesh.new()
	resBoxMesh.size = vc3Size
	return resBoxMesh


static func _cyl(fltTop: float, fltBottom: float, fltHeight: float) -> CylinderMesh:
	var resCylinderMesh := CylinderMesh.new()
	resCylinderMesh.top_radius = fltTop
	resCylinderMesh.bottom_radius = fltBottom
	resCylinderMesh.height = fltHeight
	resCylinderMesh.radial_segments = 20
	return resCylinderMesh
