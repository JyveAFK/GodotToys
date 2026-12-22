class_name StateMachine
extends Node
## Node-based finite state machine. Child nodes extending State are the states.
##
##   Enemy (CharacterBody3D)
##   └─ StateMachine   (nodInitialState = Patrol)
##      ├─ Patrol      (extends State)
##      ├─ Chase
##      └─ Attack
##
## The machine forwards _process/_physics_process/_unhandled_input to the
## active state only, and switches when a state emits `finished`.
## See demos/enemy_ai for a full example.

signal state_changed(from: StringName, to: StringName)

@export var nodInitialState: State
@export var bolDebugPrint := false

var nodCurrent: State
var dicStates: Dictionary = {}  # StringName -> State


func _ready() -> void:
	for nodChild in get_children():
		if nodChild is State:
			var nodState := nodChild as State
			dicStates[nodState.name] = nodState
			nodState.nodActor = get_parent()
			nodState.finished.connect(transition_to)
	if nodInitialState == null and get_child_count() > 0:
		nodInitialState = get_child(0) as State
	# Wait for the owner to be ready so states can safely use its nodes.
	if owner and not owner.is_node_ready():
		await owner.ready
	nodCurrent = nodInitialState
	if nodCurrent:
		nodCurrent.enter(&"", {})


func transition_to(strNextState: StringName, dicData: Dictionary = {}) -> void:
	if not dicStates.has(strNextState):
		push_error("%s: no state named %s" % [get_parent().name, strNextState])
		return
	var strPrevious := nodCurrent.name if nodCurrent else &""
	if nodCurrent:
		nodCurrent.exit()
	nodCurrent = dicStates[strNextState]
	if bolDebugPrint:
		print("%s: %s -> %s" % [get_parent().name, strPrevious, strNextState])
	nodCurrent.enter(strPrevious, dicData)
	state_changed.emit(strPrevious, strNextState)


func _unhandled_input(resEvent: InputEvent) -> void:
	if nodCurrent:
		nodCurrent.handle_input(resEvent)


func _process(fltDelta: float) -> void:
	if nodCurrent:
		nodCurrent.update(fltDelta)


func _physics_process(fltDelta: float) -> void:
	if nodCurrent:
		nodCurrent.physics_update(fltDelta)
