class_name Chest
extends StaticBody3D
## Opens once and gives its contents. Also in the "persist" group, so the
## save system remembers that it was looted (see save_data/load_data).

signal looted(items: Dictionary)

## item_id -> amount
@export var contents := {&"potion": 2, &"coin": 25, &"gem": 1}

var is_open := false
var _lid := Node3D.new()


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(SaveManager.PERSIST_GROUP)
	collision_layer = Layers.WORLD | Layers.INTERACTABLE
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.6, 0.7)
	base.mesh = bm
	base.position.y = 0.3
	base.material_override = LevelBuilder.material(Color(0.5, 0.32, 0.15))
	add_child(base)
	_lid.position = Vector3(0, 0.6, 0.35)  # hinge at the back edge
	var lid_mesh := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.25, 0.15, 0.75)
	lid_mesh.mesh = lm
	lid_mesh.position = Vector3(0, 0.075, -0.35)
	lid_mesh.material_override = LevelBuilder.material(Color(0.6, 0.4, 0.2))
	_lid.add_child(lid_mesh)
	add_child(_lid)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 0.75, 0.7)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.375
	add_child(cs)


func can_interact(_interactor: Node) -> bool:
	return not is_open


func get_interaction_prompt() -> String:
	return "Open chest"


func interact(_interactor: Node) -> void:
	is_open = true
	create_tween().tween_property(_lid, "rotation_degrees:x", -110.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for id: StringName in contents:
		var item := ItemDatabase.get_item(id)
		if item:
			GameState.inventory.add_item(item, contents[id])
			EventBus.item_picked_up.emit(id, contents[id])
	looted.emit(contents)


# --- persistence ---------------------------------------------------------

func save_data() -> Dictionary:
	return {"is_open": is_open}


func load_data(data: Dictionary) -> void:
	is_open = data.get("is_open", false)
	_lid.rotation_degrees.x = -110.0 if is_open else 0.0
