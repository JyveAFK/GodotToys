extends Node3D
## Particles demo (all effects built in particle_factory.gd):
##   * campfire: fire + smoke + embers + a flickering OmniLight3D
##   * grinding wheel: a continuous stream of sparks that bounce off the floor
##     (GPUParticlesCollisionBox3D - GPU particles only collide with these
##     special collider nodes, not with normal physics bodies)
##   * left-click the ground: one-shot explosion at that point
## Glow is enabled on the Environment so additive particles bloom.

var _nodExplosion: Node3D
var _nodFireLight := OmniLight3D.new()
var _resNoise := FastNoiseLite.new()
var _fltTime := 0.0
var _dicEffects := {}  # name -> Array[GPUParticles3D]
var _nodPivot := Node3D.new()
var _nodCam := Camera3D.new()


func _ready() -> void:
	var nodWorldEnvironment := LevelBuilder.add_environment(self)
	# Dusk lighting so the glow reads well.
	var resEnv := nodWorldEnvironment.environment
	resEnv.glow_enabled = true
	resEnv.glow_intensity = 0.7
	resEnv.glow_bloom = 0.1
	resEnv.background_energy_multiplier = 0.35
	resEnv.ambient_light_energy = 0.35
	(get_node("Sun") as DirectionalLight3D).light_energy = 0.25
	LevelBuilder.add_floor(self, Vector2(40, 40))

	# Sparks only collide with GPUParticlesCollision* nodes: give them a floor.
	var nodFloorCol := GPUParticlesCollisionBox3D.new()
	nodFloorCol.size = Vector3(40, 1, 40)
	nodFloorCol.position.y = -0.5
	add_child(nodFloorCol)

	_build_campfire(Vector3(-2.5, 0, 0))
	_build_grinder(Vector3(2.5, 0, 0))
	_nodExplosion = ParticleFactory.explosion()
	add_child(_nodExplosion)

	_nodPivot.position = Vector3(0, 1.2, 0)
	_nodPivot.rotation_degrees = Vector3(-18, 0, 0)
	add_child(_nodPivot)
	_nodCam.position.z = 9.0
	_nodPivot.add_child(_nodCam)
	_build_ui()
	DemoOverlay.set_help("Left-click the ground: explosion.  RMB drag: orbit  Wheel: zoom.  Toggle effects on the left.")


func _build_campfire(vc3Pos: Vector3) -> void:
	for intIndex in 4:  # crossed logs
		var resLogMesh := CylinderMesh.new()
		resLogMesh.top_radius = 0.09
		resLogMesh.bottom_radius = 0.11
		resLogMesh.height = 1.0
		var nodMeshInstance3D := MeshInstance3D.new()
		nodMeshInstance3D.mesh = resLogMesh
		nodMeshInstance3D.material_override = LevelBuilder.material(Color(0.3, 0.18, 0.1))
		nodMeshInstance3D.position = vc3Pos + Vector3(0, 0.12, 0)
		nodMeshInstance3D.rotation_degrees = Vector3(80, intIndex * 45.0, 0)
		add_child(nodMeshInstance3D)
	var nodFire := ParticleFactory.fire()
	nodFire.position = vc3Pos + Vector3(0, 0.2, 0)
	add_child(nodFire)
	var nodSmoke := ParticleFactory.smoke()
	nodSmoke.position = vc3Pos + Vector3(0, 1.0, 0)
	add_child(nodSmoke)
	var nodEmbers := ParticleFactory.embers()
	nodEmbers.position = vc3Pos + Vector3(0, 0.4, 0)
	add_child(nodEmbers)
	_dicEffects["Fire"] = [nodFire]
	_dicEffects["Smoke"] = [nodSmoke]
	_dicEffects["Embers"] = [nodEmbers]
	_nodFireLight.position = vc3Pos + Vector3(0, 0.8, 0)
	_nodFireLight.light_color = Color(1.0, 0.55, 0.2)
	_nodFireLight.omni_range = 7.0
	_nodFireLight.shadow_enabled = true
	add_child(_nodFireLight)


func _build_grinder(vc3Pos: Vector3) -> void:
	LevelBuilder.add_box(self, vc3Pos + Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 0.6), Color(0.3, 0.32, 0.36))
	var resWheelMesh := CylinderMesh.new()
	resWheelMesh.top_radius = 0.35
	resWheelMesh.bottom_radius = 0.35
	resWheelMesh.height = 0.08
	var nodWheel := Rotator.new()  # the @tool spinner from core/components
	nodWheel.intAxis = 0
	nodWheel.fltDegreesPerSecond = 900.0
	nodWheel.position = vc3Pos + Vector3(0, 1.25, 0)
	add_child(nodWheel)
	var nodMeshInstance3D := MeshInstance3D.new()
	nodMeshInstance3D.mesh = resWheelMesh
	nodMeshInstance3D.material_override = LevelBuilder.material(Color(0.6, 0.6, 0.62), 0.4)
	nodMeshInstance3D.rotation_degrees.z = 90.0
	nodWheel.add_child(nodMeshInstance3D)
	var nodSparks := ParticleFactory.sparks()
	# Spray sideways-down off the bottom front of the wheel, like a real grinder.
	nodSparks.position = vc3Pos + Vector3(0, 0.95, 0.3)
	(nodSparks.process_material as ParticleProcessMaterial).direction = Vector3(0, 0.4, 1)
	add_child(nodSparks)
	_dicEffects["Sparks"] = [nodSparks]


func _process(fltDelta: float) -> void:
	# Flicker: noise is smoother than randf(), which would strobe.
	_fltTime += fltDelta
	_nodFireLight.light_energy = 2.2 + _resNoise.get_noise_1d(_fltTime * 60.0) * 1.2 if (_dicEffects["Fire"][0] as GPUParticles3D).emitting else 0.0


func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseButton and resEvent.pressed:
		var resInputEventMouseButton := resEvent as InputEventMouseButton
		if resInputEventMouseButton.button_index == MOUSE_BUTTON_LEFT:
			_explode_at_mouse(resInputEventMouseButton.position)
		elif resInputEventMouseButton.button_index == MOUSE_BUTTON_WHEEL_UP:
			_nodCam.position.z = maxf(_nodCam.position.z - 0.8, 2.0)
		elif resInputEventMouseButton.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_nodCam.position.z = minf(_nodCam.position.z + 0.8, 30.0)
	elif resEvent is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var vc2Relative := (resEvent as InputEventMouseMotion).relative
		_nodPivot.rotation.y -= vc2Relative.x * 0.005
		_nodPivot.rotation.x = clampf(_nodPivot.rotation.x - vc2Relative.y * 0.005, -1.4, 0.1)


## Mouse position -> 3D ray -> where it hits the ground plane (y = 0).
func _explode_at_mouse(vc2ScreenPos: Vector2) -> void:
	var vc3From := _nodCam.project_ray_origin(vc2ScreenPos)
	var vc3Dir := _nodCam.project_ray_normal(vc2ScreenPos)
	var objHit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(vc3From, vc3Dir)
	if objHit != null:
		explode(objHit)


func explode(vc3At: Vector3) -> void:
	_nodExplosion.global_position = vc3At + Vector3.UP * 0.3
	for nodGPUParticles3D: GPUParticles3D in _nodExplosion.get_children():
		nodGPUParticles3D.restart()  # one_shot emitters fire again from the start
	var nodFlash := OmniLight3D.new()
	nodFlash.light_color = Color(1, 0.7, 0.3)
	nodFlash.omni_range = 10.0
	nodFlash.light_energy = 8.0
	nodFlash.position = vc3At + Vector3.UP
	add_child(nodFlash)
	var objTween := nodFlash.create_tween()
	objTween.tween_property(nodFlash, "light_energy", 0.0, 0.4)
	objTween.tween_callback(nodFlash.queue_free)
	AudioManager.play_sfx(AudioManager.beep(70.0, 0.35, 0.7))


func _build_ui() -> void:
	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodVBoxContainer := VBoxContainer.new()
	nodVBoxContainer.position = Vector2(12, 80)
	nodUi.add_child(nodVBoxContainer)
	for strEffectName: String in _dicEffects:
		var nodCheckBox := CheckBox.new()
		nodCheckBox.text = strEffectName
		nodCheckBox.button_pressed = true
		nodCheckBox.focus_mode = Control.FOCUS_NONE
		nodCheckBox.toggled.connect(func(bolOn: bool) -> void:
			for nodGPUParticles3D: GPUParticles3D in _dicEffects[strEffectName]:
				nodGPUParticles3D.emitting = bolOn)  # existing particles finish their life, no pop
		nodVBoxContainer.add_child(nodCheckBox)
	var nodButton := Button.new()
	nodButton.text = "Explosion"
	nodButton.focus_mode = Control.FOCUS_NONE
	nodButton.pressed.connect(explode.bind(Vector3(0, 0, 2)))
	nodVBoxContainer.add_child(nodButton)
	var nodAmount := HSlider.new()
	nodAmount.custom_minimum_size.x = 200
	nodAmount.min_value = 20
	nodAmount.max_value = 2000
	nodAmount.value = 120
	var nodLabel := Label.new()
	nodLabel.text = "Spark amount: 120"
	nodAmount.value_changed.connect(func(fltX: float) -> void:
		nodLabel.text = "Spark amount: %d" % fltX
		# Changing amount restarts the system; that's expected.
		(_dicEffects["Sparks"][0] as GPUParticles3D).amount = int(fltX))
	nodVBoxContainer.add_child(nodLabel)
	nodVBoxContainer.add_child(nodAmount)
