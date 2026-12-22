extends Node
## Input actions in one table - autoloaded as `InputSetup`.
##
## Two ways to define input in Godot:
##   1. Project Settings > Input Map (stored in project.godot [input]).
##   2. In code via InputMap.add_action / action_add_event (this file).
##
## This project does BOTH: `DEFAULT_ACTIONS` is the source of truth, and
## `tools/write_input_map.gd` copies it into project.godot so the editor shows
## the same actions. At runtime `_ready()` adds anything missing, then applies
## the player's saved remaps (see Settings + the settings menu demo).
##
## Remapping only replaces the *keyboard/mouse* binding of an action; gamepad
## bindings are left alone. Keys use physical_keycode, so WASD stays in the same
## place on AZERTY/QWERTZ keyboards.

signal action_remapped(action: StringName, event: InputEvent)

## action -> list of event descriptors.
##   {"key": KEY_W}                         physical key
##   {"mouse": MOUSE_BUTTON_LEFT}           mouse button
##   {"joy_button": JOY_BUTTON_A}           gamepad button
##   {"joy_axis": JOY_AXIS_LEFT_X, "value": -1.0}  gamepad stick/trigger direction
const DEFAULT_ACTIONS := {
	"move_left": [{"key": KEY_A}, {"key": KEY_LEFT}, {"joy_axis": JOY_AXIS_LEFT_X, "value": -1.0}],
	"move_right": [{"key": KEY_D}, {"key": KEY_RIGHT}, {"joy_axis": JOY_AXIS_LEFT_X, "value": 1.0}],
	"move_forward": [{"key": KEY_W}, {"key": KEY_UP}, {"joy_axis": JOY_AXIS_LEFT_Y, "value": -1.0}],
	"move_back": [{"key": KEY_S}, {"key": KEY_DOWN}, {"joy_axis": JOY_AXIS_LEFT_Y, "value": 1.0}],
	"jump": [{"key": KEY_SPACE}, {"joy_button": JOY_BUTTON_A}],
	"sprint": [{"key": KEY_SHIFT}, {"joy_button": JOY_BUTTON_LEFT_STICK}],
	"crouch": [{"key": KEY_CTRL}, {"key": KEY_C}, {"joy_button": JOY_BUTTON_B}],
	"interact": [{"key": KEY_E}, {"joy_button": JOY_BUTTON_X}],
	"attack": [{"mouse": MOUSE_BUTTON_LEFT}, {"joy_axis": JOY_AXIS_TRIGGER_RIGHT, "value": 1.0}],
	"aim": [{"mouse": MOUSE_BUTTON_RIGHT}, {"joy_axis": JOY_AXIS_TRIGGER_LEFT, "value": 1.0}],
	"dash": [{"key": KEY_Q}, {"joy_button": JOY_BUTTON_RIGHT_SHOULDER}],
	"reset": [{"key": KEY_R}, {"joy_button": JOY_BUTTON_BACK}],
	"handbrake": [{"key": KEY_SPACE}, {"joy_button": JOY_BUTTON_A}],
	"inventory": [{"key": KEY_I}, {"key": KEY_TAB}, {"joy_button": JOY_BUTTON_Y}],
	"pause": [{"key": KEY_ESCAPE}, {"joy_button": JOY_BUTTON_START}],
	"back_to_menu": [{"key": KEY_F1}],
	"toggle_debug": [{"key": KEY_F3}],
	"look_left": [{"joy_axis": JOY_AXIS_RIGHT_X, "value": -1.0}],
	"look_right": [{"joy_axis": JOY_AXIS_RIGHT_X, "value": 1.0}],
	"look_up": [{"joy_axis": JOY_AXIS_RIGHT_Y, "value": -1.0}],
	"look_down": [{"joy_axis": JOY_AXIS_RIGHT_Y, "value": 1.0}],
}

## Actions shown in the remapping UI (others are fixed).
const REMAPPABLE := [
	"move_forward", "move_back", "move_left", "move_right", "jump", "sprint",
	"crouch", "interact", "attack", "aim", "dash", "reset", "inventory",
]

const DEADZONE := 0.2


func _ready() -> void:
	ensure_actions()


## Adds any action from DEFAULT_ACTIONS that isn't in the InputMap yet.
func ensure_actions() -> void:
	for strAction: String in DEFAULT_ACTIONS:
		if InputMap.has_action(strAction):
			continue
		InputMap.add_action(strAction, DEADZONE)
		for dicDesc: Dictionary in DEFAULT_ACTIONS[strAction]:
			InputMap.action_add_event(strAction, make_event(dicDesc))


## Builds an InputEvent from a descriptor dictionary.
static func make_event(dicDesc: Dictionary) -> InputEvent:
	if dicDesc.has("key"):
		var resInputEventKey := InputEventKey.new()
		resInputEventKey.physical_keycode = dicDesc["key"]
		return resInputEventKey
	if dicDesc.has("mouse"):
		var resInputEventMouseButton := InputEventMouseButton.new()
		resInputEventMouseButton.button_index = dicDesc["mouse"]
		return resInputEventMouseButton
	if dicDesc.has("joy_button"):
		var resInputEventJoypadButton := InputEventJoypadButton.new()
		resInputEventJoypadButton.device = -1  # -1 = any gamepad (the default 0 would mean "first gamepad only")
		resInputEventJoypadButton.button_index = dicDesc["joy_button"]
		return resInputEventJoypadButton
	var resInputEventJoypadMotion := InputEventJoypadMotion.new()
	resInputEventJoypadMotion.device = -1
	resInputEventJoypadMotion.axis = dicDesc["joy_axis"]
	resInputEventJoypadMotion.axis_value = dicDesc.get("value", 1.0)
	return resInputEventJoypadMotion


## Restores one action (or all, if action is empty) to DEFAULT_ACTIONS.
func reset_to_defaults(strAction: StringName = &"") -> void:
	var objTargetArray: Array = DEFAULT_ACTIONS.keys() if strAction == &"" else [String(strAction)]
	for strTargetAction: String in objTargetArray:
		InputMap.action_erase_events(strTargetAction)
		for dicDesc: Dictionary in DEFAULT_ACTIONS[strTargetAction]:
			InputMap.action_add_event(strTargetAction, make_event(dicDesc))
		action_remapped.emit(StringName(strTargetAction), get_primary_event(strTargetAction))


## Replaces the first keyboard/mouse binding of `strAction` with `resEvent`.
func remap_action(strAction: StringName, resEvent: InputEvent) -> void:
	var resPrimary := get_primary_event(strAction)
	if resPrimary:
		InputMap.action_erase_event(strAction, resPrimary)
	InputMap.action_add_event(strAction, resEvent)
	action_remapped.emit(strAction, resEvent)


## First keyboard or mouse event bound to `strAction` (what the remap UI shows).
func get_primary_event(strAction: StringName) -> InputEvent:
	for resInputEvent: InputEvent in InputMap.action_get_events(strAction):
		if resInputEvent is InputEventKey or resInputEvent is InputEventMouseButton:
			return resInputEvent
	return null


## Human-readable name of an event, e.g. "W", "Left Mouse Button".
static func event_to_text(resEvent: InputEvent) -> String:
	if resEvent == null:
		return "(unbound)"
	if resEvent is InputEventKey:
		var resKeyEvent := resEvent as InputEventKey
		var intCode := resKeyEvent.physical_keycode if resKeyEvent.physical_keycode != KEY_NONE else resKeyEvent.keycode
		return OS.get_keycode_string(intCode)
	if resEvent is InputEventMouseButton:
		match (resEvent as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "Left Mouse"
			MOUSE_BUTTON_RIGHT: return "Right Mouse"
			MOUSE_BUTTON_MIDDLE: return "Middle Mouse"
			_: return "Mouse %d" % (resEvent as InputEventMouseButton).button_index
	return resEvent.as_text()


## Serialize keyboard/mouse remaps for saving (ConfigFile-friendly dictionary).
func get_remaps() -> Dictionary:
	var dicOut := {}
	for strAction: String in REMAPPABLE:
		var resInputEvent := get_primary_event(strAction)
		if resInputEvent is InputEventKey:
			dicOut[strAction] = {"key": (resInputEvent as InputEventKey).physical_keycode}
		elif resInputEvent is InputEventMouseButton:
			dicOut[strAction] = {"mouse": (resInputEvent as InputEventMouseButton).button_index}
	return dicOut


## Applies remaps produced by get_remaps().
func apply_remaps(dicRemaps: Dictionary) -> void:
	for strAction: String in dicRemaps:
		if InputMap.has_action(strAction):
			remap_action(strAction, make_event(dicRemaps[strAction]))


## Helper: read a "look" vector from the right stick (mouse look is event-based).
static func get_look_vector() -> Vector2:
	return Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
