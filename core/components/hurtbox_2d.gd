class_name Hurtbox2D
extends Area2D
## The thing that GETS HURT. Forwards hits to a HealthComponent.
##
## Set collision_mask to the layer your enemy/player hitboxes are on, e.g. a
## player hurtbox masks enemy attacks, an enemy hurtbox masks player bullets.

signal hurt(hitbox: Hitbox2D)

@export var nodHealth: HealthComponent


func _ready() -> void:
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)


func _on_area_entered(nodArea: Area2D) -> void:
	if nodArea is not Hitbox2D:
		return
	var nodHitbox := nodArea as Hitbox2D
	if nodHealth:
		nodHealth.damage(nodHitbox.fltDamage, nodHitbox.owner if nodHitbox.owner else nodHitbox)
	nodHitbox.register_hit(self)
	hurt.emit(nodHitbox)
