class_name LightSwitch
extends StaticBody3D
## A wall switch that toggles any lights assigned to it, and emits `toggled`
## so other things (doors, puzzles) can react.

signal toggled(is_on: bool)

@export var lights: Array[Light3D] = []
@export var is_on := true

var _knob: MeshInstance3D


func _ready() -> void:
	add_to_group(&"interactable")
	collision_layer = Layers.INTERACTABLE
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.25, 0.35, 0.05)
	plate.mesh = pm
	plate.material_override = LevelBuilder.material(Color(0.9, 0.9, 0.85))
	add_child(plate)
	_knob = MeshInstance3D.new()
	var km := BoxMesh.new()
	km.size = Vector3(0.06, 0.12, 0.06)
	_knob.mesh = km
	_knob.position.z = 0.04
	_knob.material_override = LevelBuilder.material(Color(0.2, 0.2, 0.2))
	add_child(_knob)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 0.5, 0.2)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	_apply()


func get_interaction_prompt() -> String:
	return "Turn lights %s" % ("off" if is_on else "on")


func interact(_interactor: Node) -> void:
	is_on = not is_on
	_apply()
	AudioManager.play_sfx(AudioManager.beep(900.0, 0.03))
	toggled.emit(is_on)


func _apply() -> void:
	_knob.rotation_degrees.x = -25.0 if is_on else 25.0
	for l in lights:
		l.visible = is_on
