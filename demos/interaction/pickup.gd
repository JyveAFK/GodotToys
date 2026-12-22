class_name Pickup
extends Area3D
## A floating item you can pick up by pressing E (or by walking into it if
## `bolAutoPickup` is on). Adds to GameState.objInventory and announces it on the
## EventBus, which is what drives quests.

signal picked_up(item: ItemData, intAmount: int)

@export var strItemId: StringName = &"coin"
@export var intAmount := 1
@export var bolAutoPickup := false

var _resItem: ItemData
var _nodMesh := MeshInstance3D.new()
var _fltTime := randf() * TAU


func _ready() -> void:
	add_to_group(&"interactable")
	collision_layer = Layers.INTERACTABLE | Layers.PICKUP
	collision_mask = Layers.PLAYER
	_resItem = ItemDatabase.get_item(strItemId)
	var resBoxMesh := BoxMesh.new()
	resBoxMesh.size = Vector3(0.35, 0.35, 0.35)
	_nodMesh.mesh = resBoxMesh
	var resMat := StandardMaterial3D.new()
	resMat.albedo_color = _resItem.colColor if _resItem else Color.MAGENTA
	resMat.emission_enabled = true
	resMat.emission = resMat.albedo_color * 0.4
	_nodMesh.material_override = resMat
	add_child(_nodMesh)
	var resShape := SphereShape3D.new()
	resShape.radius = 0.5
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	add_child(nodCollisionShape3D)
	if bolAutoPickup:
		body_entered.connect(func(nodBody: Node3D) -> void:
			if nodBody is PlayerFPS:
				interact(nodBody))


func _process(fltDelta: float) -> void:
	_fltTime += fltDelta
	_nodMesh.rotation.y += fltDelta * 1.5
	_nodMesh.position.y = sin(_fltTime * 2.0) * 0.1


func get_interaction_prompt() -> String:
	var strNameText := _resItem.strDisplayName if _resItem else String(strItemId)
	return "Pick up %s%s" % [strNameText, (" x%d" % intAmount) if intAmount > 1 else ""]


func interact(_nodInteractor: Node) -> void:
	if _resItem == null:
		return
	var intLeftover := GameState.objInventory.add_item(_resItem, intAmount)
	if intLeftover == intAmount:
		return  # inventory full: leave it where it is
	EventBus.item_picked_up.emit(strItemId, intAmount - intLeftover)
	picked_up.emit(_resItem, intAmount - intLeftover)
	AudioManager.play_sfx(AudioManager.beep(1100.0, 0.07))
	if intLeftover > 0:
		intAmount = intLeftover
	else:
		queue_free()
