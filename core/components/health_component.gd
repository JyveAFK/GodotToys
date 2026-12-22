class_name HealthComponent
extends Node
## Reusable health: add as a child of anything that can be hurt.
##
## Composition over inheritance: players, enemies, crates and turrets all get
## health by adding this node instead of sharing a base class.
##
##   $HealthComponent.damage(10, self)
##   $HealthComponent.died.connect(_on_died)

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, source: Node)
signal healed(amount: float)
signal died

@export var max_health := 100.0
## Seconds of invulnerability after a hit (0 = none). Stops multi-hit per frame.
@export var invulnerability_time := 0.0

var current_health: float
var is_dead := false
var _invulnerable_until := 0.0


func _ready() -> void:
	current_health = max_health


func damage(amount: float, source: Node = null) -> void:
	if is_dead or amount <= 0.0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _invulnerable_until:
		return
	_invulnerable_until = now + invulnerability_time
	current_health = maxf(current_health - amount, 0.0)
	damaged.emit(amount, source)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		is_dead = true
		died.emit()


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	var before := current_health
	current_health = minf(current_health + amount, max_health)
	if current_health > before:
		healed.emit(current_health - before)
		health_changed.emit(current_health, max_health)


func revive() -> void:
	is_dead = false
	current_health = max_health
	health_changed.emit(current_health, max_health)


## Finds a HealthComponent on `node` or its direct children (or null).
## Lets weapons damage anything without knowing what it is.
static func find_in(node: Node) -> HealthComponent:
	if node is HealthComponent:
		return node
	for child in node.get_children():
		if child is HealthComponent:
			return child
	return null


func get_ratio() -> float:
	return current_health / max_health if max_health > 0.0 else 0.0
