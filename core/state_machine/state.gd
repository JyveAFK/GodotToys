class_name State
extends Node
## Base class for one state in a StateMachine. Extend it and override the hooks.
##
## A state asks to change by emitting `finished`:
##     finished.emit(&"Chase")
## so states never need references to each other - only names.

@warning_ignore("unused_signal")
signal finished(next_state: StringName, data: Dictionary)

## The node being controlled (the StateMachine's parent). Set by the machine.
var actor: Node


func enter(_previous: StringName, _data: Dictionary) -> void:
	pass


func exit() -> void:
	pass


func handle_input(_event: InputEvent) -> void:
	pass


func update(_delta: float) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass
