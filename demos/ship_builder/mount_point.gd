@tool
class_name MountPoint
extends Marker3D
## A place on the ship where a part can go. Place these in the ship scene in
## the editor (they're Marker3Ds: position + rotation = where and which way a
## part sits) and set what they accept in the Inspector.
## @tool so the ring is visible while you place them in the editor.

enum State { IDLE, VALID, INVALID, HOVER }

@export var mount_id: StringName = &"mount"
## Part categories allowed here, e.g. ["weapon"], ["engine"], ["utility", "weapon"].
@export var categories: PackedStringArray = ["weapon"]
## Largest part size allowed: 1 = small only, 2 = small or large.
@export_range(1, 2) var max_size := 1:
	set(v):
		max_size = v
		_rebuild_ring()
## Storage slots accept anything and aren't part of the ship's loadout.
@export var is_storage := false

var part: ShipPart = null

var _ring: MeshInstance3D
var _ring_mat := StandardMaterial3D.new()
var _label := Label3D.new()


func _ready() -> void:
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rebuild_ring()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 36
	_label.outline_size = 10
	_label.position.y = 1.9
	_label.visible = false
	add_child(_label)
	set_state(State.IDLE)


func _rebuild_ring() -> void:
	if _ring == null:
		_ring = MeshInstance3D.new()
		_ring.material_override = _ring_mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring, false, Node.INTERNAL_MODE_FRONT)  # internal: not saved into the scene
	var t := TorusMesh.new()
	var r := 0.55 if max_size == 1 else 0.9
	t.inner_radius = r - 0.06
	t.outer_radius = r
	_ring.mesh = t
	_ring.position.y = 0.03


func is_free() -> bool:
	return part == null


## The placement rule: right category and not too big.
func can_accept(p: ShipPart) -> bool:
	if p == null:
		return false
	if is_storage:
		return true
	return p.get_category() in categories and p.get_size() <= max_size


## state is a State value (typed as int: enums of @tool class_name scripts
## can trip the type checker when used from other scripts).
func set_state(state: int) -> void:
	match state:
		State.IDLE:
			_ring_mat.albedo_color = Color(1, 1, 1, 0.35) if not is_storage else Color(1, 1, 1, 0.15)
		State.VALID:
			_ring_mat.albedo_color = Color(0.2, 1.0, 0.4, 0.9)
		State.INVALID:
			_ring_mat.albedo_color = Color(1.0, 0.25, 0.2, 0.35)
		State.HOVER:
			_ring_mat.albedo_color = Color(1.0, 0.9, 0.2, 1.0)
	_label.visible = state == State.HOVER
	_label.text = "%s\n%s %s" % [mount_id, " / ".join(categories) if not is_storage else "storage", ("large" if max_size >= 2 else "small")]


func describe() -> String:
	return "%s [%s, %s]" % [mount_id, ", ".join(categories), ("large" if max_size >= 2 else "small")]
