class_name Door
extends Node3D
## Hinged door that swings open away from the player, optionally locked
## until the player has a key item in GameState.objInventory.
##
## Built in code: a pivot at the hinge with an AnimatableBody3D panel, so the
## physics body moves with the tween and pushes things properly.

signal opened
signal closed

@export var fltWidth := 1.6
@export var fltHeight := 2.4
@export var fltOpenAngleDeg := 100.0
@export var strRequiredItem: StringName = &""  ## e.g. &"key". Empty = unlocked.
@export var bolConsumeItem := false

var bolIsOpen := false
var _nodPivot := Node3D.new()
var _nodPanel := AnimatableBody3D.new()
var _objTween: Tween


func _ready() -> void:
	add_to_group(&"interactable")
	add_child(_nodPivot)
	_nodPanel.collision_layer = Layers.WORLD | Layers.INTERACTABLE
	_nodPanel.position = Vector3(fltWidth / 2.0, fltHeight / 2.0, 0)
	var resMesh := BoxMesh.new()
	resMesh.size = Vector3(fltWidth, fltHeight, 0.12)
	var nodMeshInstance3D := MeshInstance3D.new()
	nodMeshInstance3D.mesh = resMesh
	nodMeshInstance3D.material_override = LevelBuilder.material(Color(0.55, 0.35, 0.2) if strRequiredItem == &"" else Color(0.6, 0.15, 0.15))
	var resShape := BoxShape3D.new()
	resShape.size = resMesh.size
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	_nodPanel.add_child(nodMeshInstance3D)
	_nodPanel.add_child(nodCollisionShape3D)
	_nodPivot.add_child(_nodPanel)


func get_interaction_prompt() -> String:
	if bolIsOpen:
		return "Close door"
	if strRequiredItem != &"" and not GameState.objInventory.has(strRequiredItem):
		return "Locked (needs %s)" % ItemDatabase.get_item(strRequiredItem).strDisplayName if ItemDatabase.get_item(strRequiredItem) else "Locked"
	return "Open door"


func interact(nodInteractor: Node) -> void:
	if bolIsOpen:
		_swing(0.0)
		bolIsOpen = false
		closed.emit()
		return
	if strRequiredItem != &"":
		if not GameState.objInventory.has(strRequiredItem):
			AudioManager.play_sfx(AudioManager.beep(140.0, 0.12))
			return
		if bolConsumeItem:
			GameState.objInventory.remove_item(strRequiredItem)
		strRequiredItem = &""  # unlocked for good
	# Open away from whoever opened it: which side of the door are they on?
	var vc3Local := to_local((nodInteractor as Node3D).global_position)
	var fltSignDir := -1.0 if vc3Local.z > 0.0 else 1.0
	_swing(fltOpenAngleDeg * fltSignDir)
	bolIsOpen = true
	opened.emit()


func _swing(fltAngleDeg: float) -> void:
	if _objTween:
		_objTween.kill()
	_objTween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_objTween.tween_property(_nodPivot, "rotation_degrees:y", fltAngleDeg, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	AudioManager.play_sfx(AudioManager.beep(300.0, 0.15, 0.25))
