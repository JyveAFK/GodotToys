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

@export var fltWalkSpeed := 2.5
@export var fltRunSpeed := 5.0
@export var fltSightRange := 18.0
@export_range(10, 180) var fltFovDeg := 110.0
@export var fltAttackRange := 2.0
@export var fltAttackDamage := 10.0
@export var fltAttackCooldown := 1.0
@export var fltTurnSpeed := 8.0

## Set by the level: who to hunt and where to patrol.
var nodTarget: Node3D
var vc3PatrolPointArray: Array[Vector3] = []
var vc3LastKnownTargetPosition := Vector3.ZERO

var _fltGravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var nodAgent: NavigationAgent3D = $NavigationAgent3D
@onready var nodHealth: HealthComponent = $HealthComponent
@onready var nodStateMachine: StateMachine = $StateMachine
@onready var nodStatusLabel: Label3D = $StatusLabel
@onready var nodModel: Node3D = $Model


func _ready() -> void:
	nodHealth.health_changed.connect(func(_fltCurrent: float, _fltMaximum: float) -> void: _update_label())
	nodHealth.damaged.connect(_on_damaged)
	nodHealth.died.connect(func() -> void: nodStateMachine.transition_to(&"Dead"))
	nodStateMachine.state_changed.connect(func(_strFrom: StringName, _strTo: StringName) -> void: _update_label())


## Walks toward agent.target_position. Call every physics frame from a state.
func move_along_path(fltSpeed: float, fltDelta: float) -> void:
	if not is_on_floor():
		velocity.y -= _fltGravity * fltDelta
	if nodAgent.is_navigation_finished():
		velocity.x = move_toward(velocity.x, 0.0, fltSpeed)
		velocity.z = move_toward(velocity.z, 0.0, fltSpeed)
	else:
		var vc3Next := nodAgent.get_next_path_position()
		var vc3Dir := vc3Next - global_position
		vc3Dir.y = 0.0
		vc3Dir = vc3Dir.normalized()
		velocity.x = vc3Dir.x * fltSpeed
		velocity.z = vc3Dir.z * fltSpeed
		face(global_position + vc3Dir, fltDelta)
	move_and_slide()


## Stands still (but still falls) - used while attacking or waiting.
func stand(fltDelta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _fltGravity * fltDelta
	move_and_slide()


func face(vc3Point: Vector3, fltDelta: float) -> void:
	var vc3Dir := vc3Point - global_position
	vc3Dir.y = 0.0
	if vc3Dir.length_squared() < 0.0001:
		return
	var fltTargetYaw := atan2(-vc3Dir.x, -vc3Dir.z)
	rotation.y = lerp_angle(rotation.y, fltTargetYaw, 1.0 - exp(-fltTurnSpeed * fltDelta))


## Distance + field-of-view cone + line-of-sight raycast.
func can_see_target() -> bool:
	if not is_instance_valid(nodTarget):
		return false
	var vc3Eyes := global_position + Vector3.UP * 1.5
	var vc3TargetPoint := nodTarget.global_position + Vector3.UP * 1.2
	var vc3ToTarget := vc3TargetPoint - vc3Eyes
	if vc3ToTarget.length() > fltSightRange:
		return false
	var vc3Forward := -global_basis.z
	if vc3Forward.angle_to(Vector3(vc3ToTarget.x, 0, vc3ToTarget.z)) > deg_to_rad(fltFovDeg) / 2.0:
		return false
	# Raycast through the physics space directly (no RayCast3D node needed).
	var objQuery := PhysicsRayQueryParameters3D.create(vc3Eyes, vc3TargetPoint, Layers.WORLD)
	var dicHit := get_world_3d().direct_space_state.intersect_ray(objQuery)
	if not dicHit.is_empty():
		return false  # a wall is in the way
	vc3LastKnownTargetPosition = nodTarget.global_position
	return true


func distance_to_target() -> float:
	return global_position.distance_to(nodTarget.global_position) if is_instance_valid(nodTarget) else INF


func _on_damaged(_fltAmount: float, nodSource: Node) -> void:
	# Getting shot makes us aware of the shooter even from behind.
	if nodSource is Node3D and nodStateMachine.nodCurrent and nodStateMachine.nodCurrent.name in [&"Patrol"]:
		vc3LastKnownTargetPosition = (nodSource as Node3D).global_position
		nodStateMachine.transition_to(&"Chase")
	var nodBody := $Model/Body as MeshInstance3D
	nodBody.material_overlay = _flash_material()
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		if is_instance_valid(nodBody):
			nodBody.material_overlay = null)


func _flash_material() -> StandardMaterial3D:
	var resStandardMaterial3D := StandardMaterial3D.new()
	resStandardMaterial3D.albedo_color = Color(1, 1, 1, 0.7)
	resStandardMaterial3D.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	resStandardMaterial3D.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return resStandardMaterial3D


func _update_label() -> void:
	var strStateName := nodStateMachine.nodCurrent.name if nodStateMachine.nodCurrent else &"-"
	nodStatusLabel.text = "%s\n%d HP" % [strStateName, ceili(nodHealth.fltCurrentHealth)]
