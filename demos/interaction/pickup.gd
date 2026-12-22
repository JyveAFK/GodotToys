class_name Pickup
extends Area3D
## A floating item you can pick up by pressing E (or by walking into it if
## `auto_pickup` is on). Adds to GameState.inventory and announces it on the
## EventBus, which is what drives quests.

signal picked_up(item: ItemData, amount: int)

@export var item_id: StringName = &"coin"
@export var amount := 1
@export var auto_pickup := false

var _item: ItemData
var _mesh := MeshInstance3D.new()
var _time := randf() * TAU


func _ready() -> void:
	add_to_group(&"interactable")
	collision_layer = Layers.INTERACTABLE | Layers.PICKUP
	collision_mask = Layers.PLAYER
	_item = ItemDatabase.get_item(item_id)
	var m := BoxMesh.new()
	m.size = Vector3(0.35, 0.35, 0.35)
	_mesh.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _item.color if _item else Color.MAGENTA
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.4
	_mesh.material_override = mat
	add_child(_mesh)
	var shape := SphereShape3D.new()
	shape.radius = 0.5
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	if auto_pickup:
		body_entered.connect(func(body: Node3D) -> void:
			if body is PlayerFPS:
				interact(body))


func _process(delta: float) -> void:
	_time += delta
	_mesh.rotation.y += delta * 1.5
	_mesh.position.y = sin(_time * 2.0) * 0.1


func get_interaction_prompt() -> String:
	var name_text := _item.display_name if _item else String(item_id)
	return "Pick up %s%s" % [name_text, (" x%d" % amount) if amount > 1 else ""]


func interact(_interactor: Node) -> void:
	if _item == null:
		return
	var leftover := GameState.inventory.add_item(_item, amount)
	if leftover == amount:
		return  # inventory full: leave it where it is
	EventBus.item_picked_up.emit(item_id, amount - leftover)
	picked_up.emit(_item, amount - leftover)
	AudioManager.play_sfx(AudioManager.beep(1100.0, 0.07))
	if leftover > 0:
		amount = leftover
	else:
		queue_free()
