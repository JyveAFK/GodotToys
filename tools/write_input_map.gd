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
	var count := 0
	for action: String in InputSetupScript.DEFAULT_ACTIONS:
		var events: Array[InputEvent] = []
		for desc: Dictionary in InputSetupScript.DEFAULT_ACTIONS[action]:
			events.append(InputSetupScript.make_event(desc))
		ProjectSettings.set_setting("input/" + action, {
			"deadzone": InputSetupScript.DEADZONE,
			"events": events,
		})
		count += 1
		print("[write_input_map] %d/%d %s (%d events)" % [count, InputSetupScript.DEFAULT_ACTIONS.size(), action, events.size()])
	var err := ProjectSettings.save()
	print("[write_input_map] saved project.godot: %s" % error_string(err))
	quit(0 if err == OK else 1)
