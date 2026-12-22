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

@export_range(-720.0, 720.0, 1.0, "suffix:°/s") var degrees_per_second := 90.0
@export_enum("X", "Y", "Z") var axis := 1
@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if Engine.is_editor_hint() and not value:
			rotation = Vector3.ZERO  # reset when preview is switched off


func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not preview_in_editor:
		return
	var v := Vector3.ZERO
	v[axis] = 1.0
	rotate(v, deg_to_rad(degrees_per_second) * delta)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if get_child_count() == 0:
		warnings.append("Rotator has no children - add a mesh under it to see it spin.")
	if is_zero_approx(degrees_per_second):
		warnings.append("degrees_per_second is 0, nothing will rotate.")
	return warnings
