class_name Door
extends Node3D
## Hinged door that swings open away from the player, optionally locked
## until the player has a key item in GameState.inventory.
##
## Built in code: a pivot at the hinge with an AnimatableBody3D panel, so the
## physics body moves with the tween and pushes things properly.

signal opened
signal closed

@export var width := 1.6
@export var height := 2.4
@export var open_angle_deg := 100.0
@export var required_item: StringName = &""  ## e.g. &"key". Empty = unlocked.
@export var consume_item := false

var is_open := false
var _pivot := Node3D.new()
var _panel := AnimatableBody3D.new()
var _tween: Tween


func _ready() -> void:
	add_to_group(&"interactable")
	add_child(_pivot)
	_panel.collision_layer = Layers.WORLD | Layers.INTERACTABLE
	_panel.position = Vector3(width / 2.0, height / 2.0, 0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, 0.12)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = LevelBuilder.material(Color(0.55, 0.35, 0.2) if required_item == &"" else Color(0.6, 0.15, 0.15))
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_panel.add_child(mi)
	_panel.add_child(cs)
	_pivot.add_child(_panel)


func get_interaction_prompt() -> String:
	if is_open:
		return "Close door"
	if required_item != &"" and not GameState.inventory.has(required_item):
		return "Locked (needs %s)" % ItemDatabase.get_item(required_item).display_name if ItemDatabase.get_item(required_item) else "Locked"
	return "Open door"


func interact(interactor: Node) -> void:
	if is_open:
		_swing(0.0)
		is_open = false
		closed.emit()
		return
	if required_item != &"":
		if not GameState.inventory.has(required_item):
			AudioManager.play_sfx(AudioManager.beep(140.0, 0.12))
			return
		if consume_item:
			GameState.inventory.remove_item(required_item)
		required_item = &""  # unlocked for good
	# Open away from whoever opened it: which side of the door are they on?
	var local := to_local((interactor as Node3D).global_position)
	var sign_dir := -1.0 if local.z > 0.0 else 1.0
	_swing(open_angle_deg * sign_dir)
	is_open = true
	opened.emit()


func _swing(angle_deg: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(_pivot, "rotation_degrees:y", angle_deg, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	AudioManager.play_sfx(AudioManager.beep(300.0, 0.15, 0.25))
