class_name PartCatalog
## Every kind of ship part, as data, plus builders for their placeholder
## meshes (simple guns made of primitives - swap in your own .glb scenes by
## returning `load("res://...").instantiate()` from build_visual()).
##
## category: which mount points may take it (MountPoint.categories)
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


static func get_info(part_type: StringName) -> Dictionary:
	return PARTS.get(part_type, {})


static func size_name(size: int) -> String:
	return "large" if size >= 2 else "small"


## Builds the visual. Every part's forward (the way guns point) is -Z.
static func build_visual(part_type: StringName) -> Node3D:
	var info := get_info(part_type)
	var color: Color = info.get("color", Color.MAGENTA)
	var root := Node3D.new()
	match part_type:
		&"cannon":
			_add(root, _cyl(0.35, 0.4, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, color)
			_add(root, _box(Vector3(0.45, 0.3, 0.55)), Vector3(0, 0.45, 0), Vector3.ZERO, color)
			_add(root, _cyl(0.07, 0.08, 1.1), Vector3(0, 0.5, -0.75), Vector3(90, 0, 0), color.darkened(0.3))
		&"twin_gun":
			_add(root, _cyl(0.35, 0.4, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, color)
			_add(root, _box(Vector3(0.6, 0.3, 0.5)), Vector3(0, 0.45, 0), Vector3.ZERO, color)
			for x in [-0.15, 0.15]:
				_add(root, _cyl(0.05, 0.05, 0.9), Vector3(x, 0.48, -0.65), Vector3(90, 0, 0), color.darkened(0.35))
		&"missile_pod":
			_add(root, _cyl(0.55, 0.6, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, color.darkened(0.2))
			_add(root, _box(Vector3(1.1, 0.8, 1.0)), Vector3(0, 0.75, 0), Vector3(-10, 0, 0), color)
			for x in 3:
				for y in 2:
					_add(root, _cyl(0.12, 0.12, 0.1), Vector3(-0.35 + x * 0.35, 0.6 + y * 0.32, -0.55), Vector3(80, 0, 0), Color(0.15, 0.15, 0.15))
		&"heavy_turret":
			_add(root, _cyl(0.7, 0.8, 0.35), Vector3(0, 0.17, 0), Vector3.ZERO, color.darkened(0.2))
			var dome := SphereMesh.new()
			dome.radius = 0.7
			dome.height = 0.7
			dome.is_hemisphere = true
			_add(root, dome, Vector3(0, 0.35, 0), Vector3.ZERO, color)
			for x in [-0.2, 0.2]:
				_add(root, _cyl(0.09, 0.11, 1.8), Vector3(x, 0.6, -1.1), Vector3(90, 0, 0), color.darkened(0.4))
		&"engine":
			_add(root, _box(Vector3(1.1, 0.9, 0.6)), Vector3(0, 0.45, 0.1), Vector3.ZERO, color)
			_add(root, _cyl(0.55, 0.4, 0.9), Vector3(0, 0.5, -0.5), Vector3(90, 0, 0), color.darkened(0.2))
			var glow := StandardMaterial3D.new()
			glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glow.albedo_color = Color(0.4, 0.8, 1.0)
			var g := _add(root, _cyl(0.38, 0.38, 0.05), Vector3(0, 0.5, -0.96), Vector3(90, 0, 0), color)
			g.material_override = glow
		&"radar":
			_add(root, _cyl(0.08, 0.1, 0.7), Vector3(0, 0.35, 0), Vector3.ZERO, color.darkened(0.3))
			var dish := Rotator.new()  # spins in game and in the editor
			dish.degrees_per_second = 90.0
			dish.position = Vector3(0, 0.75, 0)
			root.add_child(dish)
			_add(dish, _cyl(0.5, 0.15, 0.15), Vector3(0, 0, -0.1), Vector3(70, 0, 0), color)
		&"shield_gen":
			_add(root, _cyl(0.3, 0.35, 0.3), Vector3(0, 0.15, 0), Vector3.ZERO, Color(0.3, 0.32, 0.36))
			var orb := SphereMesh.new()
			orb.radius = 0.28
			orb.height = 0.56
			var m := _add(root, orb, Vector3(0, 0.55, 0), Vector3.ZERO, color)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = color
			mat.emission_enabled = true
			mat.emission = color
			m.material_override = mat
		_:
			_add(root, _box(Vector3(0.5, 0.5, 0.5)), Vector3(0, 0.25, 0), Vector3.ZERO, Color.MAGENTA)
	return root


static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = LevelBuilder.material(color, 0.5)
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = 20
	return c
