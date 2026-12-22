class_name EnemyTopDown
extends CharacterBody2D
## Simple chaser enemy built from components:
##   HealthComponent  - hit points
##   Hurtbox2D        - receives player bullets (mask = PROJECTILE)
##   Hitbox2D         - contact damage to the player (layer = ENEMY)
## plus a hit-flash shader, floating damage numbers and death particles.

signal killed(enemy: EnemyTopDown)

@export var speed := 120.0
@export var enemy_type: StringName = &"slime"

var target: Node2D
var health := HealthComponent.new()
var _visual: Polygon2D
var _flash_mat: ShaderMaterial


func _ready() -> void:
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD | Layers.ENEMY  # bump into each other instead of stacking
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CircleShape2D.new()
	shape.radius = 15
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)

	_visual = LevelBuilder.make_circle_polygon(15, Color(0.45, 0.85, 0.35), 8)
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = preload("res://demos/shaders/hit_flash.gdshader")
	_visual.material = _flash_mat
	add_child(_visual)

	health.max_health = 60.0
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	var hurtbox := Hurtbox2D.new()
	hurtbox.collision_layer = 0
	hurtbox.collision_mask = Layers.PROJECTILE
	hurtbox.health = health
	var hs := CollisionShape2D.new()
	hs.shape = shape
	hurtbox.add_child(hs)
	add_child(hurtbox)

	var hitbox := Hitbox2D.new()
	hitbox.collision_layer = Layers.ENEMY
	hitbox.collision_mask = 0
	hitbox.damage = 15.0
	var hb := CollisionShape2D.new()
	var hb_shape := CircleShape2D.new()
	hb_shape.radius = 17
	hb.shape = hb_shape
	hitbox.add_child(hb)
	add_child(hitbox)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var dir := global_position.direction_to(target.global_position)
	velocity = velocity.lerp(dir * speed, 1.0 - exp(-4.0 * delta))
	move_and_slide()


func _on_damaged(amount: float, _source: Node) -> void:
	_flash_mat.set_shader_parameter(&"flash_amount", 1.0)
	create_tween().tween_method(
		func(v: float) -> void: _flash_mat.set_shader_parameter(&"flash_amount", v), 1.0, 0.0, 0.15)
	velocity -= global_position.direction_to(target.global_position) * 220.0  # knockback
	_spawn_damage_number(amount)


func _spawn_damage_number(amount: float) -> void:
	var label := Label.new()
	label.text = str(int(amount))
	label.z_index = 10
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	get_parent().add_child(label)
	label.global_position = global_position + Vector2(randf_range(-10, 10), -30)
	var t := label.create_tween().set_parallel()
	t.tween_property(label, "position:y", label.position.y - 40, 0.6).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.2)
	t.chain().tween_callback(label.queue_free)


func _on_died() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 80.0
	p.initial_velocity_max = 220.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.color = Color(0.45, 0.85, 0.35)
	get_parent().add_child(p)
	p.global_position = global_position
	p.emitting = true
	p.finished.connect(p.queue_free)
	EventBus.enemy_killed.emit(enemy_type)
	killed.emit(self)
	queue_free()
