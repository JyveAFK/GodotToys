extends SceneTree
## Copies InputSetup.DEFAULT_ACTIONS into project.godot's [input] section, so the
## actions appear in Project Settings > Input Map.
##
## Run from the project folder:
##     godot --headless -s res://tools/write_input_map.gd
##
## `extends SceneTree` + `-s` runs a script with no scene, which is how you write
## command-line tools for Godot.

const InputSetupScript := preload("res://autoload/input_setup.gd")


func _initialize() -> void:
	var intCount := 0
	for strAction: String in InputSetupScript.DEFAULT_ACTIONS:
		var resEventArray: Array[InputEvent] = []
		for dicDesc: Dictionary in InputSetupScript.DEFAULT_ACTIONS[strAction]:
			resEventArray.append(InputSetupScript.make_event(dicDesc))
		ProjectSettings.set_setting("input/" + strAction, {
			"deadzone": InputSetupScript.DEADZONE,
			"events": resEventArray,
		})
		intCount += 1
		print("[write_input_map] %d/%d %s (%d events)" % [intCount, InputSetupScript.DEFAULT_ACTIONS.size(), strAction, resEventArray.size()])
	var intErr := ProjectSettings.save()
	print("[write_input_map] saved project.godot: %s" % error_string(intErr))
	quit(0 if intErr == OK else 1)
