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

@export var intMapSize := 220
@export var fltZoom := 40.0  ## metres visible across the map
@export var bolRotateWithPlayer := true

var _nodPlayer: PlayerThirdPerson
var _nodViewport := SubViewport.new()
var _nodMapCam := Camera3D.new()


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(120, 120))
	var objRng := RandomNumberGenerator.new()
	objRng.seed = 42  # same layout every run
	for intIndex in 40:
		var vc3Size := Vector3(objRng.randf_range(2, 6), objRng.randf_range(1, 6), objRng.randf_range(2, 6))
		var vc3Pos := Vector3(objRng.randf_range(-55, 55), vc3Size.y / 2.0, objRng.randf_range(-55, 55))
		if vc3Pos.length() > 8.0:
			LevelBuilder.add_box(self, vc3Pos, vc3Size, Color.from_hsv(objRng.randf(), 0.3, 0.75))
	for intIndex in 10:
		_add_marker_dot(Vector3(objRng.randf_range(-50, 50), 0.5, objRng.randf_range(-50, 50)), Color.GOLD)

	_nodPlayer = PLAYER_SCENE.instantiate() as PlayerThirdPerson
	add_child(_nodPlayer)
	_nodPlayer.position = Vector3(0, 0.1, 0)
	# Hide minimap-only markers from the main camera.
	_nodPlayer.nodCamera.cull_mask &= ~Layers.RENDER_MINIMAP_ONLY
	_add_player_arrow()

	# --- the minimap itself ---
	_nodViewport.size = Vector2i(intMapSize, intMapSize)
	_nodViewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_nodViewport)
	_nodMapCam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_nodMapCam.size = fltZoom
	_nodMapCam.cull_mask = Layers.RENDER_DEFAULT | Layers.RENDER_MINIMAP_ONLY
	_nodViewport.add_child(_nodMapCam)

	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodRect := TextureRect.new()
	nodRect.texture = _nodViewport.get_texture()
	nodRect.custom_minimum_size = Vector2(intMapSize, intMapSize)
	nodRect.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	nodRect.position = Vector2(-intMapSize - 20, 70)
	var resMat := ShaderMaterial.new()
	resMat.shader = preload("res://demos/minimap/minimap_circle.gdshader")
	nodRect.material = resMat
	nodUi.add_child(nodRect)
	var nodToggle := CheckBox.new()
	nodToggle.text = "Rotate with player"
	nodToggle.button_pressed = bolRotateWithPlayer
	nodToggle.toggled.connect(func(bolOn: bool) -> void: bolRotateWithPlayer = bolOn)
	nodToggle.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	nodToggle.position = Vector2(-intMapSize - 20, 80 + intMapSize)
	nodToggle.focus_mode = Control.FOCUS_NONE
	nodUi.add_child(nodToggle)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("Walk around - the minimap (top right) follows you. Gold dots and your arrow only exist on the map. Wheel: zoom camera.")


func _process(_fltDelta: float) -> void:
	var vc3PlayerPos := _nodPlayer.global_position
	_nodMapCam.global_position = Vector3(vc3PlayerPos.x, 60.0, vc3PlayerPos.z)
	# Looking straight down: pitch -90°. Yaw follows the camera pivot if rotating.
	var fltYaw := _nodPlayer.nodCameraPivot.global_rotation.y if bolRotateWithPlayer else 0.0
	_nodMapCam.global_rotation = Vector3(-PI / 2.0, fltYaw, 0.0)


func _add_player_arrow() -> void:
	var nodArrow := MeshInstance3D.new()
	var resPrismMesh := PrismMesh.new()
	resPrismMesh.size = Vector3(2.0, 2.6, 0.2)
	nodArrow.mesh = resPrismMesh
	nodArrow.material_override = _unshaded(Color(0.2, 0.8, 1.0))
	nodArrow.layers = Layers.RENDER_MINIMAP_ONLY
	# Lay the prism flat with its point toward the model's forward (-Z).
	nodArrow.rotation_degrees = Vector3(-90, 0, 0)
	nodArrow.position.y = 5.0
	_nodPlayer.nodModel.add_child(nodArrow)


func _add_marker_dot(vc3Pos: Vector3, colColor: Color) -> void:
	var nodDot := MeshInstance3D.new()
	var resCylinderMesh := CylinderMesh.new()
	resCylinderMesh.top_radius = 1.0
	resCylinderMesh.bottom_radius = 1.0
	resCylinderMesh.height = 0.1
	nodDot.mesh = resCylinderMesh
	nodDot.material_override = _unshaded(colColor)
	nodDot.layers = Layers.RENDER_MINIMAP_ONLY
	nodDot.position = vc3Pos + Vector3.UP * 4.0
	add_child(nodDot)
	# A visible-in-world object at the same spot.
	var nodPick := MeshInstance3D.new()
	var resSphereMesh := SphereMesh.new()
	resSphereMesh.radius = 0.4
	resSphereMesh.height = 0.8
	nodPick.mesh = resSphereMesh
	nodPick.material_override = LevelBuilder.material(colColor, 0.3)
	nodPick.position = vc3Pos
	add_child(nodPick)


func _unshaded(colColor: Color) -> StandardMaterial3D:
	var resMat := StandardMaterial3D.new()
	resMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	resMat.albedo_color = colColor
	return resMat
