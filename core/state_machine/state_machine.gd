class_name StateMachine
extends Node
## Node-based finite state machine. Child nodes extending State are the states.
##
##   Enemy (CharacterBody3D)
##   └─ StateMachine   (initial_state = Patrol)
##      ├─ Patrol      (extends State)
##      ├─ Chase
##      └─ Attack
##
## The machine forwards _process/_physics_process/_unhandled_input to the
## active state only, and switches when a state emits `finished`.
## See demos/enemy_ai for a full example.

signal state_changed(from: StringName, to: StringName)

@export var initial_state: State
@export var debug_print := false

var current: State
var states: Dictionary = {}  # StringName -> State


func _ready() -> void:
	for child in get_children():
		if child is State:
			var s := child as State
			states[s.name] = s
			s.actor = get_parent()
			s.finished.connect(transition_to)
	if initial_state == null and get_child_count() > 0:
		initial_state = get_child(0) as State
	# Wait for the owner to be ready so states can safely use its nodes.
	if owner and not owner.is_node_ready():
		await owner.ready
	current = initial_state
	if current:
		current.enter(&"", {})


func transition_to(next_state: StringName, data: Dictionary = {}) -> void:
	if not states.has(next_state):
		push_error("%s: no state named %s" % [get_parent().name, next_state])
		return
	var previous := current.name if current else &""
	if current:
		current.exit()
	current = states[next_state]
	if debug_print:
		print("%s: %s -> %s" % [get_parent().name, previous, next_state])
	current.enter(previous, data)
	state_changed.emit(previous, next_state)


func _unhandled_input(event: InputEvent) -> void:
	if current:
		current.handle_input(event)


func _process(delta: float) -> void:
	if current:
		current.update(delta)


func _physics_process(delta: float) -> void:
	if current:
		current.physics_update(delta)
