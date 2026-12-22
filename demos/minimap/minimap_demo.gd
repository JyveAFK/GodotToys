extends Node3D
## Minimap with a SubViewport.
##
##   SubViewport (shares the main World3D, so it sees the same scene)
##   └─ Camera3D (orthographic, looking straight down, follows the player)
##   TextureRect shows subviewport.get_texture(), clipped round by a shader.
##
## Render layers: marker meshes (player arrow, pickup dots) are on layer 2
## ("minimap_only"). The minimap camera's cull_mask includes layer 2; the
## main camera's cull_mask excludes it - so markers only appear on the map.

const PLAYER_SCENE := preload("res://demos/player_third_person/player_third_person.tscn")

@export var map_size := 220
@export var zoom := 40.0  ## metres visible across the map
@export var rotate_with_player := true

var _player: PlayerThirdPerson
var _viewport := SubViewport.new()
var _map_cam := Camera3D.new()


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(120, 120))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42  # same layout every run
	for i in 40:
		var size := Vector3(rng.randf_range(2, 6), rng.randf_range(1, 6), rng.randf_range(2, 6))
		var pos := Vector3(rng.randf_range(-55, 55), size.y / 2.0, rng.randf_range(-55, 55))
		if pos.length() > 8.0:
			LevelBuilder.add_box(self, pos, size, Color.from_hsv(rng.randf(), 0.3, 0.75))
	for i in 10:
		_add_marker_dot(Vector3(rng.randf_range(-50, 50), 0.5, rng.randf_range(-50, 50)), Color.GOLD)

	_player = PLAYER_SCENE.instantiate() as PlayerThirdPerson
	add_child(_player)
	_player.position = Vector3(0, 0.1, 0)
	# Hide minimap-only markers from the main camera.
	_player.camera.cull_mask &= ~Layers.RENDER_MINIMAP_ONLY
	_add_player_arrow()

	# --- the minimap itself ---
	_viewport.size = Vector2i(map_size, map_size)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_map_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_map_cam.size = zoom
	_map_cam.cull_mask = Layers.RENDER_DEFAULT | Layers.RENDER_MINIMAP_ONLY
	_viewport.add_child(_map_cam)

	var ui := CanvasLayer.new()
	add_child(ui)
	var rect := TextureRect.new()
	rect.texture = _viewport.get_texture()
	rect.custom_minimum_size = Vector2(map_size, map_size)
	rect.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rect.position = Vector2(-map_size - 20, 70)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://demos/minimap/minimap_circle.gdshader")
	rect.material = mat
	ui.add_child(rect)
	var toggle := CheckBox.new()
	toggle.text = "Rotate with player"
	toggle.button_pressed = rotate_with_player
	toggle.toggled.connect(func(on: bool) -> void: rotate_with_player = on)
	toggle.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toggle.position = Vector2(-map_size - 20, 80 + map_size)
	toggle.focus_mode = Control.FOCUS_NONE
	ui.add_child(toggle)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("Walk around - the minimap (top right) follows you. Gold dots and your arrow only exist on the map. Wheel: zoom camera.")


func _process(_delta: float) -> void:
	var p := _player.global_position
	_map_cam.global_position = Vector3(p.x, 60.0, p.z)
	# Looking straight down: pitch -90°. Yaw follows the camera pivot if rotating.
	var yaw := _player.camera_pivot.global_rotation.y if rotate_with_player else 0.0
	_map_cam.global_rotation = Vector3(-PI / 2.0, yaw, 0.0)


func _add_player_arrow() -> void:
	var arrow := MeshInstance3D.new()
	var m := PrismMesh.new()
	m.size = Vector3(2.0, 2.6, 0.2)
	arrow.mesh = m
	arrow.material_override = _unshaded(Color(0.2, 0.8, 1.0))
	arrow.layers = Layers.RENDER_MINIMAP_ONLY
	# Lay the prism flat with its point toward the model's forward (-Z).
	arrow.rotation_degrees = Vector3(-90, 0, 0)
	arrow.position.y = 5.0
	_player.model.add_child(arrow)


func _add_marker_dot(pos: Vector3, color: Color) -> void:
	var dot := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 1.0
	m.bottom_radius = 1.0
	m.height = 0.1
	dot.mesh = m
	dot.material_override = _unshaded(color)
	dot.layers = Layers.RENDER_MINIMAP_ONLY
	dot.position = pos + Vector3.UP * 4.0
	add_child(dot)
	# A visible-in-world object at the same spot.
	var pick := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.4
	s.height = 0.8
	pick.mesh = s
	pick.material_override = LevelBuilder.material(color, 0.3)
	pick.position = pos
	add_child(pick)


func _unshaded(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
