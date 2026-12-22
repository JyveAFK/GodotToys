class_name Chest
extends StaticBody3D
## Opens once and gives its contents. Also in the "persist" group, so the
## save system remembers that it was looted (see save_data/load_data).

signal looted(items: Dictionary)

## item_id -> amount
@export var dicContents := {&"potion": 2, &"coin": 25, &"gem": 1}

var bolIsOpen := false
var _nodLid := Node3D.new()


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(SaveManager.PERSIST_GROUP)
	collision_layer = Layers.WORLD | Layers.INTERACTABLE
	var nodBase := MeshInstance3D.new()
	var resBm := BoxMesh.new()
	resBm.size = Vector3(1.2, 0.6, 0.7)
	nodBase.mesh = resBm
	nodBase.position.y = 0.3
	nodBase.material_override = LevelBuilder.material(Color(0.5, 0.32, 0.15))
	add_child(nodBase)
	_nodLid.position = Vector3(0, 0.6, 0.35)  # hinge at the back edge
	var nodLidMesh := MeshInstance3D.new()
	var resBoxMesh := BoxMesh.new()
	resBoxMesh.size = Vector3(1.25, 0.15, 0.75)
	nodLidMesh.mesh = resBoxMesh
	nodLidMesh.position = Vector3(0, 0.075, -0.35)
	nodLidMesh.material_override = LevelBuilder.material(Color(0.6, 0.4, 0.2))
	_nodLid.add_child(nodLidMesh)
	add_child(_nodLid)
	var resShape := BoxShape3D.new()
	resShape.size = Vector3(1.2, 0.75, 0.7)
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	nodCollisionShape3D.position.y = 0.375
	add_child(nodCollisionShape3D)


func can_interact(_nodInteractor: Node) -> bool:
	return not bolIsOpen


func get_interaction_prompt() -> String:
	return "Open chest"


func interact(_nodInteractor: Node) -> void:
	bolIsOpen = true
	create_tween().tween_property(_nodLid, "rotation_degrees:x", -110.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for strId: StringName in dicContents:
		var resItem := ItemDatabase.get_item(strId)
		if resItem:
			GameState.objInventory.add_item(resItem, dicContents[strId])
			EventBus.item_picked_up.emit(strId, dicContents[strId])
	looted.emit(dicContents)


# --- persistence ---------------------------------------------------------

func save_data() -> Dictionary:
	return {"is_open": bolIsOpen}


func load_data(dicData: Dictionary) -> void:
	bolIsOpen = dicData.get("is_open", false)
	_nodLid.rotation_degrees.x = -110.0 if bolIsOpen else 0.0
