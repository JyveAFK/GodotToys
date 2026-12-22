class_name EnemyTopDown
extends CharacterBody2D
## Simple chaser enemy built from components:
##   HealthComponent  - hit points
##   Hurtbox2D        - receives player bullets (mask = PROJECTILE)
##   Hitbox2D         - contact damage to the player (layer = ENEMY)
## plus a hit-flash shader, floating damage numbers and death particles.

signal killed(enemy: EnemyTopDown)

@export var fltSpeed := 120.0
@export var strEnemyType: StringName = &"slime"

var nodTarget: Node2D
var nodHealth := HealthComponent.new()
var _nodVisual: Polygon2D
var _resFlashMat: ShaderMaterial


func _ready() -> void:
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD | Layers.ENEMY  # bump into each other instead of stacking
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var resShape := CircleShape2D.new()
	resShape.radius = 15
	var nodCs := CollisionShape2D.new()
	nodCs.shape = resShape
	add_child(nodCs)

	_nodVisual = LevelBuilder.make_circle_polygon(15, Color(0.45, 0.85, 0.35), 8)
	_resFlashMat = ShaderMaterial.new()
	_resFlashMat.shader = preload("res://demos/shaders/hit_flash.gdshader")
	_nodVisual.material = _resFlashMat
	add_child(_nodVisual)

	nodHealth.fltMaxHealth = 60.0
	add_child(nodHealth)
	nodHealth.damaged.connect(_on_damaged)
	nodHealth.died.connect(_on_died)

	var nodHurtbox := Hurtbox2D.new()
	nodHurtbox.collision_layer = 0
	nodHurtbox.collision_mask = Layers.PROJECTILE
	nodHurtbox.nodHealth = nodHealth
	var nodHs := CollisionShape2D.new()
	nodHs.shape = resShape
	nodHurtbox.add_child(nodHs)
	add_child(nodHurtbox)

	var nodHitbox := Hitbox2D.new()
	nodHitbox.collision_layer = Layers.ENEMY
	nodHitbox.collision_mask = 0
	nodHitbox.fltDamage = 15.0
	var nodCollisionShape2D := CollisionShape2D.new()
	var resHbShape := CircleShape2D.new()
	resHbShape.radius = 17
	nodCollisionShape2D.shape = resHbShape
	nodHitbox.add_child(nodCollisionShape2D)
	add_child(nodHitbox)


func _physics_process(fltDelta: float) -> void:
	if not is_instance_valid(nodTarget):
		return
	var vc2Dir := global_position.direction_to(nodTarget.global_position)
	velocity = velocity.lerp(vc2Dir * fltSpeed, 1.0 - exp(-4.0 * fltDelta))
	move_and_slide()


func _on_damaged(fltAmount: float, _nodSource: Node) -> void:
	_resFlashMat.set_shader_parameter(&"flash_amount", 1.0)
	create_tween().tween_method(
		func(fltValue: float) -> void: _resFlashMat.set_shader_parameter(&"flash_amount", fltValue), 1.0, 0.0, 0.15)
	velocity -= global_position.direction_to(nodTarget.global_position) * 220.0  # knockback
	_spawn_damage_number(fltAmount)


func _spawn_damage_number(fltAmount: float) -> void:
	var nodLabel := Label.new()
	nodLabel.text = str(int(fltAmount))
	nodLabel.z_index = 10
	nodLabel.add_theme_color_override("font_outline_color", Color.BLACK)
	nodLabel.add_theme_constant_override("outline_size", 4)
	get_parent().add_child(nodLabel)
	nodLabel.global_position = global_position + Vector2(randf_range(-10, 10), -30)
	var objTween := nodLabel.create_tween().set_parallel()
	objTween.tween_property(nodLabel, "position:y", nodLabel.position.y - 40, 0.6).set_ease(Tween.EASE_OUT)
	objTween.tween_property(nodLabel, "modulate:a", 0.0, 0.6).set_delay(0.2)
	objTween.chain().tween_callback(nodLabel.queue_free)


func _on_died() -> void:
	var nodCPUParticles2D := CPUParticles2D.new()
	nodCPUParticles2D.one_shot = true
	nodCPUParticles2D.amount = 24
	nodCPUParticles2D.lifetime = 0.5
	nodCPUParticles2D.explosiveness = 1.0
	nodCPUParticles2D.spread = 180.0
	nodCPUParticles2D.initial_velocity_min = 80.0
	nodCPUParticles2D.initial_velocity_max = 220.0
	nodCPUParticles2D.gravity = Vector2.ZERO
	nodCPUParticles2D.scale_amount_min = 3.0
	nodCPUParticles2D.scale_amount_max = 6.0
	nodCPUParticles2D.color = Color(0.45, 0.85, 0.35)
	get_parent().add_child(nodCPUParticles2D)
	nodCPUParticles2D.global_position = global_position
	nodCPUParticles2D.emitting = true
	nodCPUParticles2D.finished.connect(nodCPUParticles2D.queue_free)
	EventBus.enemy_killed.emit(strEnemyType)
	killed.emit(self)
	queue_free()
