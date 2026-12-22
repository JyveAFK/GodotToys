class_name HitscanWeapon
extends Node3D
## Instant-hit gun. Attach under a Camera3D; fires along the camera's -Z.
##
## Shows: PhysicsRayQueryParameters3D + direct_space_state.intersect_ray,
## excluding the shooter, finding a HealthComponent on whatever was hit,
## a fading tracer line drawn with ImmediateMesh, and impact sparks.

signal fired
signal hit_something(collider: Object, position: Vector3)

@export var fltDamage := 25.0
@export var fltFireRate := 6.0
@export var fltRangeM := 100.0
@export var nodShooter: CollisionObject3D  ## excluded from the ray

var _fltCooldown := 0.0


func _process(fltDelta: float) -> void:
	_fltCooldown -= fltDelta
	if Input.is_action_pressed(&"attack") and _fltCooldown <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_fltCooldown = 1.0 / fltFireRate
		fire()


func fire() -> void:
	var vc3From := global_position
	var vc3To := vc3From - global_basis.z * fltRangeM
	var objQuery := PhysicsRayQueryParameters3D.create(vc3From, vc3To, Layers.WORLD | Layers.ENEMY)
	if nodShooter:
		objQuery.exclude = [nodShooter.get_rid()]
	var dicHit := get_world_3d().direct_space_state.intersect_ray(objQuery)
	var vc3End := vc3To
	if not dicHit.is_empty():
		vc3End = dicHit.position
		var nodHp := HealthComponent.find_in(dicHit.collider)
		if nodHp:
			nodHp.damage(fltDamage, nodShooter)
		elif dicHit.collider is RigidBody3D:
			(dicHit.collider as RigidBody3D).apply_impulse(-global_basis.z * 4.0, vc3End - dicHit.collider.global_position)
		_spawn_sparks(vc3End, dicHit.normal)
		hit_something.emit(dicHit.collider, vc3End)
	_spawn_tracer(vc3From + Vector3.DOWN * 0.15 - global_basis.z * 0.5, vc3End)
	AudioManager.play_sfx(AudioManager.beep(180.0, 0.07, 0.5), -4.0)
	fired.emit()


func _spawn_tracer(vc3From: Vector3, vc3To: Vector3) -> void:
	var resMesh := ImmediateMesh.new()
	resMesh.surface_begin(Mesh.PRIMITIVE_LINES)
	resMesh.surface_add_vertex(vc3From)
	resMesh.surface_add_vertex(vc3To)
	resMesh.surface_end()
	var resMat := StandardMaterial3D.new()
	resMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	resMat.albedo_color = Color(1, 0.9, 0.5)
	resMat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var nodMeshInstance3D := MeshInstance3D.new()
	nodMeshInstance3D.mesh = resMesh
	nodMeshInstance3D.material_override = resMat
	nodMeshInstance3D.top_level = true  # vertices are in world space
	get_tree().current_scene.add_child(nodMeshInstance3D)
	var objTween := nodMeshInstance3D.create_tween()
	objTween.tween_property(resMat, "albedo_color:a", 0.0, 0.12)
	objTween.tween_callback(nodMeshInstance3D.queue_free)


func _spawn_sparks(vc3Pos: Vector3, vc3Normal: Vector3) -> void:
	var nodCPUParticles3D := CPUParticles3D.new()
	nodCPUParticles3D.one_shot = true
	nodCPUParticles3D.emitting = false
	nodCPUParticles3D.amount = 12
	nodCPUParticles3D.lifetime = 0.3
	nodCPUParticles3D.explosiveness = 1.0
	nodCPUParticles3D.direction = vc3Normal
	nodCPUParticles3D.spread = 45.0
	nodCPUParticles3D.initial_velocity_min = 2.0
	nodCPUParticles3D.initial_velocity_max = 5.0
	var resSphereMesh := SphereMesh.new()
	resSphereMesh.radius = 0.03
	resSphereMesh.height = 0.06
	var resMat := StandardMaterial3D.new()
	resMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	resMat.albedo_color = Color(1, 0.8, 0.3)
	resSphereMesh.material = resMat
	nodCPUParticles3D.mesh = resSphereMesh
	get_tree().current_scene.add_child(nodCPUParticles3D)
	nodCPUParticles3D.global_position = vc3Pos
	nodCPUParticles3D.emitting = true
	nodCPUParticles3D.finished.connect(nodCPUParticles3D.queue_free)
