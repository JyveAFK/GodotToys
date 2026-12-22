class_name ShipPart
extends Node3D
## A part that can be picked up and mounted. Its visual comes from PartCatalog;
## a StaticBody3D on the INTERACTABLE layer lets the mouse ray pick it.
## While mounted it's a CHILD of its MountPoint, so it moves with the ship.

## Unique per instance ("cannon_1") so saves can tell two cannons apart.
@export var strPartId: StringName
@export var strPartType: StringName
## Extra rotation around the mount's up axis, set with the mouse wheel.
@export var fltYawDeg := 0.0

var nodMount: MountPoint
var _nodBody := StaticBody3D.new()
var _resHoverMat := StandardMaterial3D.new()


func _ready() -> void:
	var nodVisual := PartCatalog.build_visual(strPartType)
	nodVisual.name = "Visual"
	add_child(nodVisual)
	var dicInfo := PartCatalog.get_info(strPartType)
	var fltBoxSize: float = 0.8 if dicInfo.get("size", 1) == 1 else 1.3
	var resShape := BoxShape3D.new()
	resShape.size = Vector3(fltBoxSize * 1.2, fltBoxSize, fltBoxSize * 1.6)
	var nodCollisionShape3D := CollisionShape3D.new()
	nodCollisionShape3D.shape = resShape
	nodCollisionShape3D.position.y = fltBoxSize / 2.0
	_nodBody.add_child(nodCollisionShape3D)
	_nodBody.collision_layer = Layers.INTERACTABLE
	_nodBody.collision_mask = 0
	add_child(_nodBody)
	_resHoverMat.albedo_color = Color(1, 1, 0.6, 0.25)
	_resHoverMat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_resHoverMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func get_info() -> Dictionary:
	return PartCatalog.get_info(strPartType)


func get_size() -> int:
	return get_info().get("size", 1)


func get_category() -> String:
	return get_info().get("category", "")


func display_name() -> String:
	return "%s (%s)" % [get_info().get("name", strPartType), strPartId]


## Highlight by layering a translucent material over every mesh.
func set_highlight(bolOn: bool) -> void:
	for nodNode in find_children("*", "MeshInstance3D", true, false):
		(nodNode as MeshInstance3D).material_overlay = _resHoverMat if bolOn else null


## Stop the mouse ray hitting this part while it's being carried.
func set_pickable(bolOn: bool) -> void:
	_nodBody.collision_layer = Layers.INTERACTABLE if bolOn else 0
