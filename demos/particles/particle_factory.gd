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
static func soft_circle(intSize := 64) -> GradientTexture2D:
	var resGradient := Gradient.new()
	resGradient.set_color(0, Color(1, 1, 1, 1))
	resGradient.set_color(1, Color(1, 1, 1, 0))
	resGradient.add_point(0.35, Color(1, 1, 1, 0.8))
	var resTex := GradientTexture2D.new()
	resTex.gradient = resGradient
	resTex.fill = GradientTexture2D.FILL_RADIAL
	resTex.fill_from = Vector2(0.5, 0.5)
	resTex.fill_to = Vector2(1.0, 0.5)
	resTex.width = intSize
	resTex.height = intSize
	return resTex


## Gradient (colour + alpha over lifetime) as a texture for color_ramp.
static func ramp(objOffsetArray: Array, objColorArray: Array) -> GradientTexture1D:
	var resGradient := Gradient.new()
	resGradient.offsets = PackedFloat32Array(objOffsetArray)
	resGradient.colors = PackedColorArray(objColorArray)
	var resTex := GradientTexture1D.new()
	resTex.gradient = resGradient
	return resTex


## Curve (e.g. size over lifetime) as a texture for scale_curve.
static func curve(vc2PointArray: Array[Vector2]) -> CurveTexture:
	var resCurve := Curve.new()
	for vc2Point in vc2PointArray:
		resCurve.add_point(vc2Point)
	var resTex := CurveTexture.new()
	resTex.curve = resCurve
	return resTex


## Material for the particle quads.
##   additive = true: colours add up and glow (fire, sparks, magic). Order-independent.
##   additive = false: normal alpha blending (smoke, dust). Can sort badly, so
##   draw_order = DRAW_ORDER_VIEW_DEPTH on the emitter helps.
static func quad_material(bolAdditive: bool, resTexture: Texture2D = null) -> StandardMaterial3D:
	var resStandardMaterial3D := StandardMaterial3D.new()
	resStandardMaterial3D.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	resStandardMaterial3D.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	resStandardMaterial3D.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if bolAdditive else BaseMaterial3D.BLEND_MODE_MIX
	resStandardMaterial3D.vertex_color_use_as_albedo = true  # REQUIRED for color_ramp / color to show
	resStandardMaterial3D.albedo_texture = resTexture if resTexture else soft_circle()
	resStandardMaterial3D.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES  # face the camera, allow rotation
	resStandardMaterial3D.no_depth_test = false
	resStandardMaterial3D.disable_receive_shadows = true
	return resStandardMaterial3D


static func _emitter(intAmount: int, fltLifetime: float, vc2QuadSize: Vector2, resMat: Material) -> GPUParticles3D:
	var nodGPUParticles3D := GPUParticles3D.new()
	nodGPUParticles3D.amount = intAmount
	nodGPUParticles3D.lifetime = fltLifetime
	var resQuad := QuadMesh.new()
	resQuad.size = vc2QuadSize
	resQuad.material = resMat
	nodGPUParticles3D.draw_pass_1 = resQuad
	nodGPUParticles3D.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Particles are culled by this box. Too small = effect pops out of view.
	nodGPUParticles3D.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 12, 12))
	return nodGPUParticles3D


## Fast, glowing, streaky sparks that fall and bounce off colliders.
static func sparks() -> GPUParticles3D:
	var resParticleProcessMaterial := ParticleProcessMaterial.new()
	resParticleProcessMaterial.direction = Vector3(0, 1, 0)
	resParticleProcessMaterial.spread = 35.0
	resParticleProcessMaterial.initial_velocity_min = 4.0
	resParticleProcessMaterial.initial_velocity_max = 9.0
	resParticleProcessMaterial.gravity = Vector3(0, -9.8, 0)
	resParticleProcessMaterial.damping_min = 0.5
	resParticleProcessMaterial.damping_max = 1.5
	resParticleProcessMaterial.scale_min = 0.6
	resParticleProcessMaterial.scale_max = 1.2
	resParticleProcessMaterial.color_ramp = ramp([0.0, 0.3, 1.0], [Color(1, 1, 0.85), Color(1, 0.6, 0.15), Color(0.8, 0.15, 0.0, 0.0)])
	resParticleProcessMaterial.scale_curve = curve([Vector2(0, 1), Vector2(1, 0.2)])
	# Bounce off GPUParticlesCollision* nodes (the demo adds a floor box).
	resParticleProcessMaterial.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	resParticleProcessMaterial.collision_bounce = 0.35
	resParticleProcessMaterial.collision_friction = 0.3
	var nodGPUParticles3D := _emitter(120, 1.1, Vector2(0.03, 0.35), quad_material(true))
	# Stretch along the direction of travel: Y axis follows velocity, Z faces the camera.
	nodGPUParticles3D.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	(nodGPUParticles3D.draw_pass_1.surface_get_material(0) as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	nodGPUParticles3D.process_material = resParticleProcessMaterial
	nodGPUParticles3D.collision_base_size = 0.02
	return nodGPUParticles3D


## Flames: rise, shrink, go yellow -> orange -> red -> transparent. Additive.
static func fire() -> GPUParticles3D:
	var resParticleProcessMaterial := ParticleProcessMaterial.new()
	resParticleProcessMaterial.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	resParticleProcessMaterial.emission_sphere_radius = 0.25
	resParticleProcessMaterial.direction = Vector3(0, 1, 0)
	resParticleProcessMaterial.spread = 12.0
	resParticleProcessMaterial.initial_velocity_min = 0.6
	resParticleProcessMaterial.initial_velocity_max = 1.4
	resParticleProcessMaterial.gravity = Vector3(0, 2.5, 0)  # hot air rises: "gravity" pointing up
	resParticleProcessMaterial.angle_min = -180.0
	resParticleProcessMaterial.angle_max = 180.0
	resParticleProcessMaterial.angular_velocity_min = -60.0
	resParticleProcessMaterial.angular_velocity_max = 60.0
	resParticleProcessMaterial.scale_min = 0.7
	resParticleProcessMaterial.scale_max = 1.3
	resParticleProcessMaterial.scale_curve = curve([Vector2(0, 0.4), Vector2(0.25, 1.0), Vector2(1, 0.1)])
	# Additive particles add up: keep per-particle colours/alpha modest or the
	# middle of the fire blows out to pure white.
	resParticleProcessMaterial.color_ramp = ramp([0.0, 0.2, 0.55, 1.0], [
		Color(1.0, 0.8, 0.4, 0.0), Color(1.0, 0.55, 0.15, 0.45), Color(0.9, 0.22, 0.04, 0.3), Color(0.3, 0.04, 0.0, 0.0)])
	resParticleProcessMaterial.turbulence_enabled = true  # flickery, licking flames
	resParticleProcessMaterial.turbulence_noise_strength = 0.6
	resParticleProcessMaterial.turbulence_noise_scale = 2.5
	resParticleProcessMaterial.turbulence_influence_min = 0.05
	resParticleProcessMaterial.turbulence_influence_max = 0.15
	var nodGPUParticles3D := _emitter(60, 0.9, Vector2(0.6, 0.6), quad_material(true))
	nodGPUParticles3D.process_material = resParticleProcessMaterial
	return nodGPUParticles3D


## Smoke: slow, grows big, fades in then out. Alpha-blended, sorted by depth.
static func smoke() -> GPUParticles3D:
	var resParticleProcessMaterial := ParticleProcessMaterial.new()
	resParticleProcessMaterial.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	resParticleProcessMaterial.emission_sphere_radius = 0.3
	resParticleProcessMaterial.direction = Vector3(0, 1, 0)
	resParticleProcessMaterial.spread = 15.0
	resParticleProcessMaterial.initial_velocity_min = 0.5
	resParticleProcessMaterial.initial_velocity_max = 1.0
	resParticleProcessMaterial.gravity = Vector3(0.4, 0.8, 0)  # rises and drifts in the "wind" (+X)
	resParticleProcessMaterial.damping_min = 0.2
	resParticleProcessMaterial.damping_max = 0.4
	resParticleProcessMaterial.angle_min = -180.0
	resParticleProcessMaterial.angle_max = 180.0
	resParticleProcessMaterial.angular_velocity_min = -20.0
	resParticleProcessMaterial.angular_velocity_max = 20.0
	resParticleProcessMaterial.scale_curve = curve([Vector2(0, 0.5), Vector2(1, 3.0)])
	resParticleProcessMaterial.scale_min = 0.8
	resParticleProcessMaterial.scale_max = 1.2
	resParticleProcessMaterial.color_ramp = ramp([0.0, 0.15, 0.6, 1.0], [
		Color(0.3, 0.3, 0.3, 0.0), Color(0.35, 0.35, 0.35, 0.55), Color(0.45, 0.45, 0.45, 0.3), Color(0.55, 0.55, 0.55, 0.0)])
	resParticleProcessMaterial.turbulence_enabled = true
	resParticleProcessMaterial.turbulence_noise_strength = 0.4
	resParticleProcessMaterial.turbulence_noise_scale = 4.0
	var resMat := quad_material(false)
	resMat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL  # smoke is lit by the scene
	var nodGPUParticles3D := _emitter(70, 4.0, Vector2(0.9, 0.9), resMat)
	nodGPUParticles3D.process_material = resParticleProcessMaterial
	nodGPUParticles3D.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH  # back-to-front for alpha blending
	return nodGPUParticles3D


## Tiny glowing embers drifting up out of the fire.
static func embers() -> GPUParticles3D:
	var resParticleProcessMaterial := ParticleProcessMaterial.new()
	resParticleProcessMaterial.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	resParticleProcessMaterial.emission_sphere_radius = 0.3
	resParticleProcessMaterial.direction = Vector3(0, 1, 0)
	resParticleProcessMaterial.spread = 25.0
	resParticleProcessMaterial.initial_velocity_min = 1.0
	resParticleProcessMaterial.initial_velocity_max = 2.5
	resParticleProcessMaterial.gravity = Vector3(0, 0.6, 0)
	resParticleProcessMaterial.turbulence_enabled = true
	resParticleProcessMaterial.turbulence_noise_strength = 1.5
	resParticleProcessMaterial.turbulence_noise_scale = 1.5
	resParticleProcessMaterial.scale_min = 0.5
	resParticleProcessMaterial.scale_max = 1.0
	resParticleProcessMaterial.color_ramp = ramp([0.0, 0.7, 1.0], [Color(1, 0.8, 0.3), Color(1, 0.35, 0.05), Color(0.6, 0.1, 0.0, 0.0)])
	var nodGPUParticles3D := _emitter(30, 2.5, Vector2(0.06, 0.06), quad_material(true))
	nodGPUParticles3D.process_material = resParticleProcessMaterial
	return nodGPUParticles3D


## One-shot burst: a flash of fire, a ring of sparks and a puff of smoke.
## Call restart() on the returned node (and its children) to fire again.
static func explosion() -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = "Explosion"
	var nodFlash := fire()
	nodFlash.one_shot = true
	nodFlash.explosiveness = 1.0  # all particles at once instead of a steady stream
	nodFlash.amount = 40
	nodFlash.lifetime = 0.6
	var resFpm := nodFlash.process_material as ParticleProcessMaterial
	resFpm.spread = 180.0
	resFpm.initial_velocity_min = 2.0
	resFpm.initial_velocity_max = 4.0
	resFpm.gravity = Vector3(0, 1, 0)
	resFpm.damping_min = 4.0
	resFpm.damping_max = 6.0
	var nodBurst := sparks()
	nodBurst.one_shot = true
	nodBurst.explosiveness = 0.95
	nodBurst.amount = 160
	var resSpm := nodBurst.process_material as ParticleProcessMaterial
	resSpm.spread = 180.0
	resSpm.initial_velocity_min = 6.0
	resSpm.initial_velocity_max = 14.0
	var nodPuff := smoke()
	nodPuff.one_shot = true
	nodPuff.explosiveness = 0.8
	nodPuff.amount = 24
	nodPuff.lifetime = 3.0
	var resPpm := nodPuff.process_material as ParticleProcessMaterial
	resPpm.spread = 180.0
	resPpm.initial_velocity_min = 1.0
	resPpm.initial_velocity_max = 2.0
	for nodGPUParticles3D: GPUParticles3D in [nodFlash, nodBurst, nodPuff]:
		nodGPUParticles3D.emitting = false
		nodRoot.add_child(nodGPUParticles3D)
	return nodRoot
