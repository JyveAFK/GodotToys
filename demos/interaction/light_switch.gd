class_name LightSwitch
extends StaticBody3D
## A wall switch that toggles any lights assigned to it, and emits `toggled`
## so other things (doors, puzzles) can react.

signal toggled(bolIsOn: bool)

@export var nodLightArray: Array[Light3D] = []
@export var bolIsOn := true

var _nodKnob: MeshInstance3D


func _ready() -> void:
	add_to_group(&"interactable")
	collision_layer = Layers.INTERACTABLE
	var nodPlate := MeshInstance3D.new()
	var resPm := BoxMesh.new()
	resPm.size = Vector3(0.25, 0.35, 0.05)
	nodPlate.mesh = resPm
	nodPlate.material_override = LevelBuilder.material(Color(0.9, 0.9, 0.85))
	add_child(nodPlate)
	_nodKnob = MeshInstance3D.new()
	var resBoxMesh := BoxMesh.new()
	resBoxMesh.size = Vector3(0.06, 0.12, 0.06)
	_nodKnob.mesh = resBoxMesh
	_nodKnob.position.z = 0.04
	_nodKnob.material_override = LevelBuilder.material(Color(0.2, 0.2, 0.2))
	add_child(_nodKnob)
	var resShape := BoxShape3D.new()
	resShape.size = Vector3(0.4, 0.5, 0.2)
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	add_child(nodCollisionShape3D)
	_apply()


func get_interaction_prompt() -> String:
	return "Turn lights %s" % ("off" if bolIsOn else "on")


func interact(_nodInteractor: Node) -> void:
	bolIsOn = not bolIsOn
	_apply()
	AudioManager.play_sfx(AudioManager.beep(900.0, 0.03))
	toggled.emit(bolIsOn)


func _apply() -> void:
	_nodKnob.rotation_degrees.x = -25.0 if bolIsOn else 25.0
	for nodLight3D in nodLightArray:
		nodLight3D.visible = bolIsOn
