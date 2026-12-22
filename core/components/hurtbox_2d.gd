class_name Hurtbox2D
extends Area2D
## The thing that GETS HURT. Forwards hits to a HealthComponent.
##
## Set collision_mask to the layer your enemy/player hitboxes are on, e.g. a
## player hurtbox masks enemy attacks, an enemy hurtbox masks player bullets.

signal hurt(hitbox: Hitbox2D)

@export var health: HealthComponent


func _ready() -> void:
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area2D) -> void:
	if area is not Hitbox2D:
		return
	var hitbox := area as Hitbox2D
	if health:
		health.damage(hitbox.damage, hitbox.owner if hitbox.owner else hitbox)
	hitbox.register_hit(self)
	hurt.emit(hitbox)
