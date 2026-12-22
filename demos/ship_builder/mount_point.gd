@tool
class_name MountPoint
extends Marker3D
## A place on the ship where a part can go. Place these in the ship scene in
## the editor (they're Marker3Ds: position + rotation = where and which way a
## part sits) and set what they accept in the Inspector.
## @tool so the ring is visible while you place them in the editor.

enum State { IDLE, VALID, INVALID, HOVER }

@export var strMountId: StringName = &"mount"
## Part categories allowed here, e.g. ["weapon"], ["engine"], ["utility", "weapon"].
@export var strCategoryArray: PackedStringArray = ["weapon"]
## Largest part size allowed: 1 = small only, 2 = small or large.
@export_range(1, 2) var intMaxSize := 1:
	set(intValue):
		intMaxSize = intValue
		_rebuild_ring()
## Storage slots accept anything and aren't part of the ship's loadout.
@export var bolIsStorage := false

var nodPart: ShipPart = null

var _nodRing: MeshInstance3D
var _resRingMat := StandardMaterial3D.new()
var _nodLabel := Label3D.new()


func _ready() -> void:
	_resRingMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_resRingMat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rebuild_ring()
	_nodLabel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nodLabel.no_depth_test = true
	_nodLabel.font_size = 36
	_nodLabel.outline_size = 10
	_nodLabel.position.y = 1.9
	_nodLabel.visible = false
	add_child(_nodLabel)
	set_state(State.IDLE)


func _rebuild_ring() -> void:
	if _nodRing == null:
		_nodRing = MeshInstance3D.new()
		_nodRing.material_override = _resRingMat
		_nodRing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_nodRing, false, Node.INTERNAL_MODE_FRONT)  # internal: not saved into the scene
	var resTorusMesh := TorusMesh.new()
	var fltRadius := 0.55 if intMaxSize == 1 else 0.9
	resTorusMesh.inner_radius = fltRadius - 0.06
	resTorusMesh.outer_radius = fltRadius
	_nodRing.mesh = resTorusMesh
	_nodRing.position.y = 0.03


func is_free() -> bool:
	return nodPart == null


## The placement rule: right category and not too big.
func can_accept(nodShipPart: ShipPart) -> bool:
	if nodShipPart == null:
		return false
	if bolIsStorage:
		return true
	return nodShipPart.get_category() in strCategoryArray and nodShipPart.get_size() <= intMaxSize


## state is a State value (typed as int: enums of @tool class_name scripts
## can trip the type checker when used from other scripts).
func set_state(intState: int) -> void:
	match intState:
		State.IDLE:
			_resRingMat.albedo_color = Color(1, 1, 1, 0.35) if not bolIsStorage else Color(1, 1, 1, 0.15)
		State.VALID:
			_resRingMat.albedo_color = Color(0.2, 1.0, 0.4, 0.9)
		State.INVALID:
			_resRingMat.albedo_color = Color(1.0, 0.25, 0.2, 0.35)
		State.HOVER:
			_resRingMat.albedo_color = Color(1.0, 0.9, 0.2, 1.0)
	_nodLabel.visible = intState == State.HOVER
	_nodLabel.text = "%s\n%s %s" % [strMountId, " / ".join(strCategoryArray) if not bolIsStorage else "storage", ("large" if intMaxSize >= 2 else "small")]


func describe() -> String:
	return "%s [%s, %s]" % [strMountId, ", ".join(strCategoryArray), ("large" if intMaxSize >= 2 else "small")]
