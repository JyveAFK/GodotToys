class_name Enemy3D
extends CharacterBody3D
## Navigation-driven enemy. The *behaviour* lives in StateMachine states
## (states/*.gd); this script provides shared abilities the states use:
##   move_along_path(), can_see_target(), face(), deal damage, etc.
##
## Scene layout (enemy_3d.tscn):
##   Enemy3D (CharacterBody3D)
##   ├─ CollisionShape3D
##   ├─ Model/Body, Model/Eyes (MeshInstance3D)
##   ├─ NavigationAgent3D     <- pathfinding on the baked navmesh
##   ├─ HealthComponent
##   ├─ StatusLabel (Label3D) <- shows current state + HP (billboard)
##   └─ StateMachine
##      ├─ Patrol ├─ Chase ├─ Attack └─ Dead

@export var walk_speed := 2.5
@export var run_speed := 5.0
@export var sight_range := 18.0
@export_range(10, 180) var fov_deg := 110.0
@export var attack_range := 2.0
@export var attack_damage := 10.0
@export var attack_cooldown := 1.0
@export var turn_speed := 8.0

## Set by the level: who to hunt and where to patrol.
var target: Node3D
var patrol_points: Array[Vector3] = []
var last_known_target_position := Vector3.ZERO

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var health: HealthComponent = $HealthComponent
@onready var state_machine: StateMachine = $StateMachine
@onready var status_label: Label3D = $StatusLabel
@onready var model: Node3D = $Model


func _ready() -> void:
	health.health_changed.connect(func(_c: float, _m: float) -> void: _update_label())
	health.damaged.connect(_on_damaged)
	health.died.connect(func() -> void: state_machine.transition_to(&"Dead"))
	state_machine.state_changed.connect(func(_f: StringName, _t: StringName) -> void: _update_label())


## Walks toward agent.target_position. Call every physics frame from a state.
func move_along_path(speed: float, delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	if agent.is_navigation_finished():
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)
	else:
		var next := agent.get_next_path_position()
		var dir := next - global_position
		dir.y = 0.0
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		face(global_position + dir, delta)
	move_and_slide()


## Stands still (but still falls) - used while attacking or waiting.
func stand(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()


func face(point: Vector3, delta: float) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


## Distance + field-of-view cone + line-of-sight raycast.
func can_see_target() -> bool:
	if not is_instance_valid(target):
		return false
	var eyes := global_position + Vector3.UP * 1.5
	var target_point := target.global_position + Vector3.UP * 1.2
	var to_target := target_point - eyes
	if to_target.length() > sight_range:
		return false
	var forward := -global_basis.z
	if forward.angle_to(Vector3(to_target.x, 0, to_target.z)) > deg_to_rad(fov_deg) / 2.0:
		return false
	# Raycast through the physics space directly (no RayCast3D node needed).
	var query := PhysicsRayQueryParameters3D.create(eyes, target_point, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return false  # a wall is in the way
	last_known_target_position = target.global_position
	return true


func distance_to_target() -> float:
	return global_position.distance_to(target.global_position) if is_instance_valid(target) else INF


func _on_damaged(_amount: float, source: Node) -> void:
	# Getting shot makes us aware of the shooter even from behind.
	if source is Node3D and state_machine.current and state_machine.current.name in [&"Patrol"]:
		last_known_target_position = (source as Node3D).global_position
		state_machine.transition_to(&"Chase")
	var body := $Model/Body as MeshInstance3D
	body.material_overlay = _flash_material()
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.material_overlay = null)


func _flash_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _update_label() -> void:
	var state_name := state_machine.current.name if state_machine.current else &"-"
	status_label.text = "%s\n%d HP" % [state_name, ceili(health.current_health)]
