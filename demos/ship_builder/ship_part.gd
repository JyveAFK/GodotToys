class_name ShipPart
extends Node3D
## A part that can be picked up and mounted. Its visual comes from PartCatalog;
## a StaticBody3D on the INTERACTABLE layer lets the mouse ray pick it.
## While mounted it's a CHILD of its MountPoint, so it moves with the ship.

## Unique per instance ("cannon_1") so saves can tell two cannons apart.
@export var part_id: StringName
@export var part_type: StringName
## Extra rotation around the mount's up axis, set with the mouse wheel.
@export var yaw_deg := 0.0

var mount: MountPoint
var _body := StaticBody3D.new()
var _hover_mat := StandardMaterial3D.new()


func _ready() -> void:
	var visual := PartCatalog.build_visual(part_type)
	visual.name = "Visual"
	add_child(visual)
	var info := PartCatalog.get_info(part_type)
	var s: float = 0.8 if info.get("size", 1) == 1 else 1.3
	var shape := BoxShape3D.new()
	shape.size = Vector3(s * 1.2, s, s * 1.6)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = s / 2.0
	_body.add_child(cs)
	_body.collision_layer = Layers.INTERACTABLE
	_body.collision_mask = 0
	add_child(_body)
	_hover_mat.albedo_color = Color(1, 1, 0.6, 0.25)
	_hover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func get_info() -> Dictionary:
	return PartCatalog.get_info(part_type)


func get_size() -> int:
	return get_info().get("size", 1)


func get_category() -> String:
	return get_info().get("category", "")


func display_name() -> String:
	return "%s (%s)" % [get_info().get("name", part_type), part_id]


## Highlight by layering a translucent material over every mesh.
func set_highlight(on: bool) -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _hover_mat if on else null


## Stop the mouse ray hitting this part while it's being carried.
func set_pickable(on: bool) -> void:
	_body.collision_layer = Layers.INTERACTABLE if on else 0
