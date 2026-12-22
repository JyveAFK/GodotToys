class_name Hitbox2D
extends Area2D
## The thing that HURTS (a sword swing, a bullet, spikes).
## Pairs with Hurtbox2D: when they overlap, the hurtbox applies `fltDamage`.
##
## Hitbox and hurtbox are separate Areas so a character can have one shape for
## being hit (body) and another for hitting (weapon).

signal hit(hurtbox: Hurtbox2D)

@export var fltDamage := 10.0
@export var fltKnockback := 200.0
## Remove after the first hit (bullets) or keep hurting (lava).
@export var bolOneShot := false


func _ready() -> void:
	monitoring = false  # hitboxes are detected BY hurtboxes, they don't look
	monitorable = true


func register_hit(nodHurtbox: Hurtbox2D) -> void:
	hit.emit(nodHurtbox)
	if bolOneShot:
		set_deferred(&"monitorable", false)
