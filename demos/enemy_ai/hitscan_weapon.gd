class_name HitscanWeapon
extends Node3D
## Instant-hit gun. Attach under a Camera3D; fires along the camera's -Z.
##
## Shows: PhysicsRayQueryParameters3D + direct_space_state.intersect_ray,
## excluding the shooter, finding a HealthComponent on whatever was hit,
## a fading tracer line drawn with ImmediateMesh, and impact sparks.

signal fired
signal hit_something(collider: Object, position: Vector3)

@export var damage := 25.0
@export var fire_rate := 6.0
@export var range_m := 100.0
@export var shooter: CollisionObject3D  ## excluded from the ray

var _cooldown := 0.0


func _process(delta: float) -> void:
	_cooldown -= delta
	if Input.is_action_pressed(&"attack") and _cooldown <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_cooldown = 1.0 / fire_rate
		fire()


func fire() -> void:
	var from := global_position
	var to := from - global_basis.z * range_m
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD | Layers.ENEMY)
	if shooter:
		query.exclude = [shooter.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end := to
	if not hit.is_empty():
		end = hit.position
		var hp := HealthComponent.find_in(hit.collider)
		if hp:
			hp.damage(damage, shooter)
		elif hit.collider is RigidBody3D:
			(hit.collider as RigidBody3D).apply_impulse(-global_basis.z * 4.0, end - hit.collider.global_position)
		_spawn_sparks(end, hit.normal)
		hit_something.emit(hit.collider, end)
	_spawn_tracer(from + Vector3.DOWN * 0.15 - global_basis.z * 0.5, end)
	AudioManager.play_sfx(AudioManager.beep(180.0, 0.07, 0.5), -4.0)
	fired.emit()


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	mesh.surface_add_vertex(from)
	mesh.surface_add_vertex(to)
	mesh.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.9, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.top_level = true  # vertices are in world space
	get_tree().current_scene.add_child(mi)
	var t := mi.create_tween()
	t.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	t.tween_callback(mi.queue_free)


func _spawn_sparks(pos: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 12
	p.lifetime = 0.3
	p.explosiveness = 1.0
	p.direction = normal
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	var m := SphereMesh.new()
	m.radius = 0.03
	m.height = 0.06
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.8, 0.3)
	m.material = mat
	p.mesh = m
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
