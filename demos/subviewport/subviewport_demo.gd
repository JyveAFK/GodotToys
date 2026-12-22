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

@onready var tv_viewport: SubViewport = $TVViewport
@onready var hud_viewport: SubViewport = $HUDViewport

var _panel: MeshInstance3D
var _panel_size := Vector2(2.4, 1.5)  ## metres; same aspect as the 512x320 viewport
var _pivot := Node3D.new()
var _cam := Camera3D.new()
var _hovering_panel := false


func _ready() -> void:
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(30, 30))
	_build_tv(Vector3(-2.2, 0, -2))
	_build_panel(Vector3(2.2, 0, -1.2))
	_build_pip()
	_pivot.position = Vector3(0, 1.6, -1.5)
	_pivot.rotation_degrees = Vector3(-10, 0, 0)
	add_child(_pivot)
	_cam.position.z = 6.5
	_pivot.add_child(_cam)
	_cam.make_current()  # the diorama's camera is current only in ITS viewport
	DemoOverlay.set_help("Left: TV showing another 3D scene.  Right: HUD scene on a 3D panel - click its buttons!\nRMB drag: orbit  Wheel: zoom.  Top right: the same TV texture in 2D (picture-in-picture).")


func _build_tv(pos: Vector3) -> void:
	LevelBuilder.add_box(self, pos + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 0.6), Color(0.25, 0.2, 0.18))
	LevelBuilder.add_box(self, pos + Vector3(0, 1.85, -0.05), Vector3(3.4, 2.0, 0.12), Color(0.08, 0.08, 0.09))
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.2, 1.8)  # 16:9, matches the 640x360 viewport
	screen.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tv_viewport.get_texture()
	# Unshaded: a screen emits its own light, scene lighting shouldn't darken it.
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.material_override = mat
	screen.position = pos + Vector3(0, 1.85, 0.02)
	add_child(screen)


func _build_panel(pos: Vector3) -> void:
	LevelBuilder.add_box(self, pos + Vector3(0, 0.5, 0), Vector3(2.8, 1.0, 1.2), Color(0.3, 0.32, 0.36))
	_panel = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = _panel_size
	_panel.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = hud_viewport.get_texture()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # the HUD has rounded, see-through corners
	_panel.material_override = mat
	_panel.position = pos + Vector3(0, 1.75, 0)
	_panel.rotation_degrees.x = -25.0  # tilted like a console
	add_child(_panel)
	# A thin collider so mouse rays can find the panel.
	var body := StaticBody3D.new()
	body.collision_layer = Layers.INTERACTABLE
	var shape := BoxShape3D.new()
	shape.size = Vector3(_panel_size.x, _panel_size.y, 0.02)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	_panel.add_child(body)


func _build_pip() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	frame.position = Vector2(-340, 70)
	var rect := TextureRect.new()
	rect.texture = tv_viewport.get_texture()
	rect.custom_minimum_size = Vector2(320, 180)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(rect)
	ui.add_child(frame)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var r := (event as InputEventMouseMotion).relative
		_pivot.rotation.y -= r.x * 0.005
		_pivot.rotation.x = clampf(_pivot.rotation.x - r.y * 0.005, -1.2, 0.4)
		return
	if event is InputEventMouseButton and event.pressed and not _hovering_panel:
		var b := (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP:
			_cam.position.z = maxf(_cam.position.z - 0.5, 2.0)
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			_cam.position.z = minf(_cam.position.z + 0.5, 20.0)
	if event is InputEventMouse:
		_forward_mouse(event as InputEventMouse)


## Mouse on screen -> ray into the 3D world -> hit point on the panel ->
## panel-local position -> UV (0..1) -> pixel in the HUD viewport -> push_input.
func _forward_mouse(event: InputEventMouse) -> void:
	var from := _cam.project_ray_origin(event.position)
	var to := from + _cam.project_ray_normal(event.position) * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.INTERACTABLE)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	_hovering_panel = not hit.is_empty()
	if hit.is_empty():
		return
	var local := _panel.to_local(hit.position)  # QuadMesh: x right, y up, centred
	var uv := Vector2(local.x / _panel_size.x + 0.5, 0.5 - local.y / _panel_size.y)
	var pixel := uv * Vector2(hud_viewport.size)
	var forwarded := event.duplicate() as InputEventMouse
	forwarded.position = pixel
	forwarded.global_position = pixel
	hud_viewport.push_input(forwarded)
	get_viewport().set_input_as_handled()
