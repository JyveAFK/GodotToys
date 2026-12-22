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

@export var fltMaxHealth := 100.0
## Seconds of invulnerability after a hit (0 = none). Stops multi-hit per frame.
@export var fltInvulnerabilityTime := 0.0

var fltCurrentHealth: float
var bolIsDead := false
var _fltInvulnerableUntil := 0.0


func _ready() -> void:
	fltCurrentHealth = fltMaxHealth


func damage(fltAmount: float, nodSource: Node = null) -> void:
	if bolIsDead or fltAmount <= 0.0:
		return
	var fltNow := Time.get_ticks_msec() / 1000.0
	if fltNow < _fltInvulnerableUntil:
		return
	_fltInvulnerableUntil = fltNow + fltInvulnerabilityTime
	fltCurrentHealth = maxf(fltCurrentHealth - fltAmount, 0.0)
	damaged.emit(fltAmount, nodSource)
	health_changed.emit(fltCurrentHealth, fltMaxHealth)
	if fltCurrentHealth <= 0.0:
		bolIsDead = true
		died.emit()


func heal(fltAmount: float) -> void:
	if bolIsDead or fltAmount <= 0.0:
		return
	var fltBefore := fltCurrentHealth
	fltCurrentHealth = minf(fltCurrentHealth + fltAmount, fltMaxHealth)
	if fltCurrentHealth > fltBefore:
		healed.emit(fltCurrentHealth - fltBefore)
		health_changed.emit(fltCurrentHealth, fltMaxHealth)


func revive() -> void:
	bolIsDead = false
	fltCurrentHealth = fltMaxHealth
	health_changed.emit(fltCurrentHealth, fltMaxHealth)


## Finds a HealthComponent on `nodNode` or its direct children (or null).
## Lets weapons damage anything without knowing what it is.
static func find_in(nodNode: Node) -> HealthComponent:
	if nodNode is HealthComponent:
		return nodNode
	for nodChild in nodNode.get_children():
		if nodChild is HealthComponent:
			return nodChild
	return null


func get_ratio() -> float:
	return fltCurrentHealth / fltMaxHealth if fltMaxHealth > 0.0 else 0.0
