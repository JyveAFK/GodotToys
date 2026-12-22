extends Node3D
## Particles demo (all effects built in particle_factory.gd):
##   * campfire: fire + smoke + embers + a flickering OmniLight3D
##   * grinding wheel: a continuous stream of sparks that bounce off the floor
##     (GPUParticlesCollisionBox3D - GPU particles only collide with these
##     special collider nodes, not with normal physics bodies)
##   * left-click the ground: one-shot explosion at that point
## Glow is enabled on the Environment so additive particles bloom.

var _explosion: Node3D
var _fire_light := OmniLight3D.new()
var _noise := FastNoiseLite.new()
var _time := 0.0
var _effects := {}  # name -> Array[GPUParticles3D]
var _pivot := Node3D.new()
var _cam := Camera3D.new()


func _ready() -> void:
	var we := LevelBuilder.add_environment(self)
	# Dusk lighting so the glow reads well.
	var env := we.environment
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.1
	env.background_energy_multiplier = 0.35
	env.ambient_light_energy = 0.35
	(get_node("Sun") as DirectionalLight3D).light_energy = 0.25
	LevelBuilder.add_floor(self, Vector2(40, 40))

	# Sparks only collide with GPUParticlesCollision* nodes: give them a floor.
	var floor_col := GPUParticlesCollisionBox3D.new()
	floor_col.size = Vector3(40, 1, 40)
	floor_col.position.y = -0.5
	add_child(floor_col)

	_build_campfire(Vector3(-2.5, 0, 0))
	_build_grinder(Vector3(2.5, 0, 0))
	_explosion = ParticleFactory.explosion()
	add_child(_explosion)

	_pivot.position = Vector3(0, 1.2, 0)
	_pivot.rotation_degrees = Vector3(-18, 0, 0)
	add_child(_pivot)
	_cam.position.z = 9.0
	_pivot.add_child(_cam)
	_build_ui()
	DemoOverlay.set_help("Left-click the ground: explosion.  RMB drag: orbit  Wheel: zoom.  Toggle effects on the left.")


func _build_campfire(pos: Vector3) -> void:
	for i in 4:  # crossed logs
		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.09
		log_mesh.bottom_radius = 0.11
		log_mesh.height = 1.0
		var mi := MeshInstance3D.new()
		mi.mesh = log_mesh
		mi.material_override = LevelBuilder.material(Color(0.3, 0.18, 0.1))
		mi.position = pos + Vector3(0, 0.12, 0)
		mi.rotation_degrees = Vector3(80, i * 45.0, 0)
		add_child(mi)
	var fire := ParticleFactory.fire()
	fire.position = pos + Vector3(0, 0.2, 0)
	add_child(fire)
	var smoke := ParticleFactory.smoke()
	smoke.position = pos + Vector3(0, 1.0, 0)
	add_child(smoke)
	var embers := ParticleFactory.embers()
	embers.position = pos + Vector3(0, 0.4, 0)
	add_child(embers)
	_effects["Fire"] = [fire]
	_effects["Smoke"] = [smoke]
	_effects["Embers"] = [embers]
	_fire_light.position = pos + Vector3(0, 0.8, 0)
	_fire_light.light_color = Color(1.0, 0.55, 0.2)
	_fire_light.omni_range = 7.0
	_fire_light.shadow_enabled = true
	add_child(_fire_light)


func _build_grinder(pos: Vector3) -> void:
	LevelBuilder.add_box(self, pos + Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 0.6), Color(0.3, 0.32, 0.36))
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.35
	wheel_mesh.bottom_radius = 0.35
	wheel_mesh.height = 0.08
	var wheel := Rotator.new()  # the @tool spinner from core/components
	wheel.axis = 0
	wheel.degrees_per_second = 900.0
	wheel.position = pos + Vector3(0, 1.25, 0)
	add_child(wheel)
	var mi := MeshInstance3D.new()
	mi.mesh = wheel_mesh
	mi.material_override = LevelBuilder.material(Color(0.6, 0.6, 0.62), 0.4)
	mi.rotation_degrees.z = 90.0
	wheel.add_child(mi)
	var sparks := ParticleFactory.sparks()
	# Spray sideways-down off the bottom front of the wheel, like a real grinder.
	sparks.position = pos + Vector3(0, 0.95, 0.3)
	(sparks.process_material as ParticleProcessMaterial).direction = Vector3(0, 0.4, 1)
	add_child(sparks)
	_effects["Sparks"] = [sparks]


func _process(delta: float) -> void:
	# Flicker: noise is smoother than randf(), which would strobe.
	_time += delta
	_fire_light.light_energy = 2.2 + _noise.get_noise_1d(_time * 60.0) * 1.2 if (_effects["Fire"][0] as GPUParticles3D).emitting else 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_explode_at_mouse(mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam.position.z = maxf(_cam.position.z - 0.8, 2.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam.position.z = minf(_cam.position.z + 0.8, 30.0)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var r := (event as InputEventMouseMotion).relative
		_pivot.rotation.y -= r.x * 0.005
		_pivot.rotation.x = clampf(_pivot.rotation.x - r.y * 0.005, -1.4, 0.1)


## Mouse position -> 3D ray -> where it hits the ground plane (y = 0).
func _explode_at_mouse(screen_pos: Vector2) -> void:
	var from := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit != null:
		explode(hit)


func explode(at: Vector3) -> void:
	_explosion.global_position = at + Vector3.UP * 0.3
	for p: GPUParticles3D in _explosion.get_children():
		p.restart()  # one_shot emitters fire again from the start
	var flash := OmniLight3D.new()
	flash.light_color = Color(1, 0.7, 0.3)
	flash.omni_range = 10.0
	flash.light_energy = 8.0
	flash.position = at + Vector3.UP
	add_child(flash)
	var t := flash.create_tween()
	t.tween_property(flash, "light_energy", 0.0, 0.4)
	t.tween_callback(flash.queue_free)
	AudioManager.play_sfx(AudioManager.beep(70.0, 0.35, 0.7))


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var v := VBoxContainer.new()
	v.position = Vector2(12, 80)
	ui.add_child(v)
	for effect_name: String in _effects:
		var c := CheckBox.new()
		c.text = effect_name
		c.button_pressed = true
		c.focus_mode = Control.FOCUS_NONE
		c.toggled.connect(func(on: bool) -> void:
			for p: GPUParticles3D in _effects[effect_name]:
				p.emitting = on)  # existing particles finish their life, no pop
		v.add_child(c)
	var b := Button.new()
	b.text = "Explosion"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(explode.bind(Vector3(0, 0, 2)))
	v.add_child(b)
	var amount := HSlider.new()
	amount.custom_minimum_size.x = 200
	amount.min_value = 20
	amount.max_value = 2000
	amount.value = 120
	var l := Label.new()
	l.text = "Spark amount: 120"
	amount.value_changed.connect(func(x: float) -> void:
		l.text = "Spark amount: %d" % x
		# Changing amount restarts the system; that's expected.
		(_effects["Sparks"][0] as GPUParticles3D).amount = int(x))
	v.add_child(l)
	v.add_child(amount)
