class_name Hitbox2D
extends Area2D
## The thing that HURTS (a sword swing, a bullet, spikes).
## Pairs with Hurtbox2D: when they overlap, the hurtbox applies `damage`.
##
## Hitbox and hurtbox are separate Areas so a character can have one shape for
## being hit (body) and another for hitting (weapon).

signal hit(hurtbox: Hurtbox2D)

@export var damage := 10.0
@export var knockback := 200.0
## Remove after the first hit (bullets) or keep hurting (lava).
@export var one_shot := false


func _ready() -> void:
	monitoring = false  # hitboxes are detected BY hurtboxes, they don't look
	monitorable = true


func register_hit(hurtbox: Hurtbox2D) -> void:
	hit.emit(hurtbox)
	if one_shot:
		set_deferred(&"monitorable", false)
