extends Node3D
## SubViewports: render something somewhere else, then use the result as a texture.
##
## Scene tree (see subviewport_demo.tscn):
##   SubViewportDemo
##   ├─ TVViewport (SubViewport, own_world_3d = true)
##   │  └─ Diorama        <- a whole separate 3D scene (diorama.tscn) with its own camera
##   └─ HUDViewport (SubViewport, disable_3d, transparent_bg)
##      └─ HUDPanel       <- a normal 2D UI scene (hud_panel.tscn)
##
## 1. TV screen:   material.albedo_texture = $TVViewport.get_texture()
##    own_world_3d keeps the diorama in its own World3D, so it isn't lit by,
##    and doesn't appear in, this scene. Its Camera3D (current = true) is the
##    camera of THAT viewport. (Without own_world_3d, a SubViewport's camera
##    sees the main world - that's how the minimap demo works.)
## 2. Cockpit panel: the HUD viewport's texture on a quad, and mouse clicks are
##    forwarded into it (_forward_mouse) so its buttons work in 3D.
## 3. Picture-in-picture: the SAME TV texture also shown in the 2D overlay with
##    a TextureRect. One render, used twice.
##
## Cost: each SubViewport renders every frame with UPDATE_ALWAYS. Use
## UPDATE_WHEN_VISIBLE / UPDATE_ONCE, or a smaller size, when you can.

@onready var nodTvViewport: SubViewport = $TVViewport
@onready var nodHudViewport: SubViewport = $HUDViewport

var _nodPanel: MeshInstance3D
var _vc2PanelSize := Vector2(2.4, 1.5)  ## metres; same aspect as the 512x320 viewport
var _nodPivot := Node3D.new()
var _nodCam := Camera3D.new()
var _bolHoveringPanel := false


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(30, 30))
	_build_tv(Vector3(-2.2, 0, -2))
	_build_panel(Vector3(2.2, 0, -1.2))
	_build_pip()
	_nodPivot.position = Vector3(0, 1.6, -1.5)
	_nodPivot.rotation_degrees = Vector3(-10, 0, 0)
	add_child(_nodPivot)
	_nodCam.position.z = 6.5
	_nodPivot.add_child(_nodCam)
	_nodCam.make_current()  # the diorama's camera is current only in ITS viewport
	DemoOverlay.set_help("Left: TV showing another 3D scene.  Right: HUD scene on a 3D panel - click its buttons!\nRMB drag: orbit  Wheel: zoom.  Top right: the same TV texture in 2D (picture-in-picture).")


func _build_tv(vc3Pos: Vector3) -> void:
	LevelBuilder.add_box(self, vc3Pos + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 0.6), Color(0.25, 0.2, 0.18))
	LevelBuilder.add_box(self, vc3Pos + Vector3(0, 1.85, -0.05), Vector3(3.4, 2.0, 0.12), Color(0.08, 0.08, 0.09))
	var nodScreen := MeshInstance3D.new()
	var resQuad := QuadMesh.new()
	resQuad.size = Vector2(3.2, 1.8)  # 16:9, matches the 640x360 viewport
	nodScreen.mesh = resQuad
	var resMat := StandardMaterial3D.new()
	resMat.albedo_texture = nodTvViewport.get_texture()
	# Unshaded: a screen emits its own light, scene lighting shouldn't darken it.
	resMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	nodScreen.material_override = resMat
	nodScreen.position = vc3Pos + Vector3(0, 1.85, 0.02)
	add_child(nodScreen)


func _build_panel(vc3Pos: Vector3) -> void:
	LevelBuilder.add_box(self, vc3Pos + Vector3(0, 0.5, 0), Vector3(2.8, 1.0, 1.2), Color(0.3, 0.32, 0.36))
	_nodPanel = MeshInstance3D.new()
	var resQuad := QuadMesh.new()
	resQuad.size = _vc2PanelSize
	_nodPanel.mesh = resQuad
	var resMat := StandardMaterial3D.new()
	resMat.albedo_texture = nodHudViewport.get_texture()
	resMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	resMat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # the HUD has rounded, see-through corners
	_nodPanel.material_override = resMat
	_nodPanel.position = vc3Pos + Vector3(0, 1.75, 0)
	_nodPanel.rotation_degrees.x = -25.0  # tilted like a console
	add_child(_nodPanel)
	# A thin collider so mouse rays can find the panel.
	var nodBody := StaticBody3D.new()
	nodBody.collision_layer = Layers.INTERACTABLE
	var resShape := BoxShape3D.new()
	resShape.size = Vector3(_vc2PanelSize.x, _vc2PanelSize.y, 0.02)
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	nodBody.add_child(nodCollisionShape3D)
	_nodPanel.add_child(nodBody)


func _build_pip() -> void:
	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodFrame := PanelContainer.new()
	nodFrame.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	nodFrame.position = Vector2(-340, 70)
	var nodRect := TextureRect.new()
	nodRect.texture = nodTvViewport.get_texture()
	nodRect.custom_minimum_size = Vector2(320, 180)
	nodRect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	nodRect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodFrame.add_child(nodRect)
	nodUi.add_child(nodFrame)


func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var vc2Relative := (resEvent as InputEventMouseMotion).relative
		_nodPivot.rotation.y -= vc2Relative.x * 0.005
		_nodPivot.rotation.x = clampf(_nodPivot.rotation.x - vc2Relative.y * 0.005, -1.2, 0.4)
		return
	if resEvent is InputEventMouseButton and resEvent.pressed and not _bolHoveringPanel:
		var intMouseButton := (resEvent as InputEventMouseButton).button_index
		if intMouseButton == MOUSE_BUTTON_WHEEL_UP:
			_nodCam.position.z = maxf(_nodCam.position.z - 0.5, 2.0)
		elif intMouseButton == MOUSE_BUTTON_WHEEL_DOWN:
			_nodCam.position.z = minf(_nodCam.position.z + 0.5, 20.0)
	if resEvent is InputEventMouse:
		_forward_mouse(resEvent as InputEventMouse)


## Mouse on screen -> ray into the 3D world -> hit point on the panel ->
## panel-local position -> UV (0..1) -> pixel in the HUD viewport -> push_input.
func _forward_mouse(resEvent: InputEventMouse) -> void:
	var vc3From := _nodCam.project_ray_origin(resEvent.position)
	var vc3To := vc3From + _nodCam.project_ray_normal(resEvent.position) * 100.0
	var objQuery := PhysicsRayQueryParameters3D.create(vc3From, vc3To, Layers.INTERACTABLE)
	var dicHit := get_world_3d().direct_space_state.intersect_ray(objQuery)
	_bolHoveringPanel = not dicHit.is_empty()
	if dicHit.is_empty():
		return
	var vc3Local := _nodPanel.to_local(dicHit.position)  # QuadMesh: x right, y up, centred
	var vc2Uv := Vector2(vc3Local.x / _vc2PanelSize.x + 0.5, 0.5 - vc3Local.y / _vc2PanelSize.y)
	var vc2Pixel := vc2Uv * Vector2(nodHudViewport.size)
	var resForwarded := resEvent.duplicate() as InputEventMouse
	resForwarded.position = vc2Pixel
	resForwarded.global_position = vc2Pixel
	nodHudViewport.push_input(resForwarded)
	get_viewport().set_input_as_handled()
