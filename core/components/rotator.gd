@tool
class_name Rotator
extends Node3D
## @tool example: runs in the EDITOR as well as the game, so you see the
## spin while editing. Also shows:
##   * @export_range / @export_enum / property setters that update live
##   * Engine.is_editor_hint() to separate editor-only and game-only code
##   * _get_configuration_warnings() - the yellow warning triangle in the Scene dock
##
## Add a Rotator to a scene, put a MeshInstance3D under it, and play with the
## Inspector values without running the game.

@export_range(-720.0, 720.0, 1.0, "suffix:°/s") var fltDegreesPerSecond := 90.0
@export_enum("X", "Y", "Z") var intAxis := 1
@export var bolPreviewInEditor := true:
	set(bolValue):
		bolPreviewInEditor = bolValue
		if Engine.is_editor_hint() and not bolValue:
			rotation = Vector3.ZERO  # reset when preview is switched off


func _process(fltDelta: float) -> void:
	if Engine.is_editor_hint() and not bolPreviewInEditor:
		return
	var vc3Axis := Vector3.ZERO
	vc3Axis[intAxis] = 1.0
	rotate(vc3Axis, deg_to_rad(fltDegreesPerSecond) * fltDelta)


func _get_configuration_warnings() -> PackedStringArray:
	var strWarningArray := PackedStringArray()
	if get_child_count() == 0:
		strWarningArray.append("Rotator has no children - add a mesh under it to see it spin.")
	if is_zero_approx(fltDegreesPerSecond):
		strWarningArray.append("degrees_per_second is 0, nothing will rotate.")
	return strWarningArray
