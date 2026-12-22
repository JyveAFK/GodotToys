class_name ParticleFactory
## Builds ready-to-use GPUParticles3D effects in code: sparks, fire, smoke,
## embers and an explosion burst. Every setting you'd normally click together
## in the Inspector is spelled out here, with notes on why.
##
## The three building blocks of a GPUParticles3D:
##   1. process_material (ParticleProcessMaterial) - how particles spawn & move:
##      emission shape, direction/spread, velocity, gravity, damping, scale and
##      colour over lifetime (curves/gradients), turbulence, collision.
##   2. draw_pass_1 (a Mesh, usually a QuadMesh) - what each particle looks like.
##   3. The mesh's material (StandardMaterial3D) - billboarding, blending,
##      and "use vertex colour" so the colour ramp actually shows.
##
## CPUParticles3D has the same options and runs anywhere (incl. the
## Compatibility renderer on old GPUs); GPUParticles3D scales to far more
## particles. In the editor you can convert one to the other via the toolbar.

## Soft round dot, generated: no texture files needed.
static func soft_circle(size := 64) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.8))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = size
	tex.height = size
	return tex


## Gradient (colour + alpha over lifetime) as a texture for color_ramp.
static func ramp(offsets: Array, colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


## Curve (e.g. size over lifetime) as a texture for scale_curve.
static func curve(points: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	for p in points:
		c.add_point(p)
	var tex := CurveTexture.new()
	tex.curve = c
	return tex


## Material for the particle quads.
##   additive = true: colours add up and glow (fire, sparks, magic). Order-independent.
##   additive = false: normal alpha blending (smoke, dust). Can sort badly, so
##   draw_order = DRAW_ORDER_VIEW_DEPTH on the emitter helps.
static func quad_material(additive: bool, texture: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true  # REQUIRED for color_ramp / color to show
	m.albedo_texture = texture if texture else soft_circle()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES  # face the camera, allow rotation
	m.no_depth_test = false
	m.disable_receive_shadows = true
	return m


static func _emitter(amount: int, lifetime: float, quad_size: Vector2, mat: Material) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	var quad := QuadMesh.new()
	quad.size = quad_size
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Particles are culled by this box. Too small = effect pops out of view.
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 12, 12))
	return p


## Fast, glowing, streaky sparks that fall and bounce off colliders.
static func sparks() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 35.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.damping_min = 0.5
	pm.damping_max = 1.5
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color_ramp = ramp([0.0, 0.3, 1.0], [Color(1, 1, 0.85), Color(1, 0.6, 0.15), Color(0.8, 0.15, 0.0, 0.0)])
	pm.scale_curve = curve([Vector2(0, 1), Vector2(1, 0.2)])
	# Bounce off GPUParticlesCollision* nodes (the demo adds a floor box).
	pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	pm.collision_bounce = 0.35
	pm.collision_friction = 0.3
	var p := _emitter(120, 1.1, Vector2(0.03, 0.35), quad_material(true))
	# Stretch along the direction of travel: Y axis follows velocity, Z faces the camera.
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	(p.draw_pass_1.surface_get_material(0) as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	p.process_material = pm
	p.collision_base_size = 0.02
	return p


## Flames: rise, shrink, go yellow -> orange -> red -> transparent. Additive.
static func fire() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 2.5, 0)  # hot air rises: "gravity" pointing up
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -60.0
	pm.angular_velocity_max = 60.0
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	pm.scale_curve = curve([Vector2(0, 0.4), Vector2(0.25, 1.0), Vector2(1, 0.1)])
	# Additive particles add up: keep per-particle colours/alpha modest or the
	# middle of the fire blows out to pure white.
	pm.color_ramp = ramp([0.0, 0.2, 0.55, 1.0], [
		Color(1.0, 0.8, 0.4, 0.0), Color(1.0, 0.55, 0.15, 0.45), Color(0.9, 0.22, 0.04, 0.3), Color(0.3, 0.04, 0.0, 0.0)])
	pm.turbulence_enabled = true  # flickery, licking flames
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 2.5
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	var p := _emitter(60, 0.9, Vector2(0.6, 0.6), quad_material(true))
	p.process_material = pm
	return p


## Smoke: slow, grows big, fades in then out. Alpha-blended, sorted by depth.
static func smoke() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0.4, 0.8, 0)  # rises and drifts in the "wind" (+X)
	pm.damping_min = 0.2
	pm.damping_max = 0.4
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -20.0
	pm.angular_velocity_max = 20.0
	pm.scale_curve = curve([Vector2(0, 0.5), Vector2(1, 3.0)])
	pm.scale_min = 0.8
	pm.scale_max = 1.2
	pm.color_ramp = ramp([0.0, 0.15, 0.6, 1.0], [
		Color(0.3, 0.3, 0.3, 0.0), Color(0.35, 0.35, 0.35, 0.55), Color(0.45, 0.45, 0.45, 0.3), Color(0.55, 0.55, 0.55, 0.0)])
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 4.0
	var mat := quad_material(false)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL  # smoke is lit by the scene
	var p := _emitter(70, 4.0, Vector2(0.9, 0.9), mat)
	p.process_material = pm
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH  # back-to-front for alpha blending
	return p


## Tiny glowing embers drifting up out of the fire.
static func embers() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.5
	pm.gravity = Vector3(0, 0.6, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.5
	pm.turbulence_noise_scale = 1.5
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color_ramp = ramp([0.0, 0.7, 1.0], [Color(1, 0.8, 0.3), Color(1, 0.35, 0.05), Color(0.6, 0.1, 0.0, 0.0)])
	var p := _emitter(30, 2.5, Vector2(0.06, 0.06), quad_material(true))
	p.process_material = pm
	return p


## One-shot burst: a flash of fire, a ring of sparks and a puff of smoke.
## Call restart() on the returned node (and its children) to fire again.
static func explosion() -> Node3D:
	var root := Node3D.new()
	root.name = "Explosion"
	var flash := fire()
	flash.one_shot = true
	flash.explosiveness = 1.0  # all particles at once instead of a steady stream
	flash.amount = 40
	flash.lifetime = 0.6
	var fpm := flash.process_material as ParticleProcessMaterial
	fpm.spread = 180.0
	fpm.initial_velocity_min = 2.0
	fpm.initial_velocity_max = 4.0
	fpm.gravity = Vector3(0, 1, 0)
	fpm.damping_min = 4.0
	fpm.damping_max = 6.0
	var burst := sparks()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 160
	var spm := burst.process_material as ParticleProcessMaterial
	spm.spread = 180.0
	spm.initial_velocity_min = 6.0
	spm.initial_velocity_max = 14.0
	var puff := smoke()
	puff.one_shot = true
	puff.explosiveness = 0.8
	puff.amount = 24
	puff.lifetime = 3.0
	var ppm := puff.process_material as ParticleProcessMaterial
	ppm.spread = 180.0
	ppm.initial_velocity_min = 1.0
	ppm.initial_velocity_max = 2.0
	for p: GPUParticles3D in [flash, burst, puff]:
		p.emitting = false
		root.add_child(p)
	return root
