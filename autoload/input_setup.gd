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
	for action: String in DEFAULT_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		for desc: Dictionary in DEFAULT_ACTIONS[action]:
			InputMap.action_add_event(action, make_event(desc))


## Builds an InputEvent from a descriptor dictionary.
static func make_event(desc: Dictionary) -> InputEvent:
	if desc.has("key"):
		var k := InputEventKey.new()
		k.physical_keycode = desc["key"]
		return k
	if desc.has("mouse"):
		var m := InputEventMouseButton.new()
		m.button_index = desc["mouse"]
		return m
	if desc.has("joy_button"):
		var b := InputEventJoypadButton.new()
		b.device = -1  # -1 = any gamepad (the default 0 would mean "first gamepad only")
		b.button_index = desc["joy_button"]
		return b
	var a := InputEventJoypadMotion.new()
	a.device = -1
	a.axis = desc["joy_axis"]
	a.axis_value = desc.get("value", 1.0)
	return a


## Restores one action (or all, if action is empty) to DEFAULT_ACTIONS.
func reset_to_defaults(action: StringName = &"") -> void:
	var targets: Array = DEFAULT_ACTIONS.keys() if action == &"" else [String(action)]
	for a: String in targets:
		InputMap.action_erase_events(a)
		for desc: Dictionary in DEFAULT_ACTIONS[a]:
			InputMap.action_add_event(a, make_event(desc))
		action_remapped.emit(StringName(a), get_primary_event(a))


## Replaces the first keyboard/mouse binding of `action` with `event`.
func remap_action(action: StringName, event: InputEvent) -> void:
	var primary := get_primary_event(action)
	if primary:
		InputMap.action_erase_event(action, primary)
	InputMap.action_add_event(action, event)
	action_remapped.emit(action, event)


## First keyboard or mouse event bound to `action` (what the remap UI shows).
func get_primary_event(action: StringName) -> InputEvent:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return e
	return null


## Human-readable name of an event, e.g. "W", "Left Mouse Button".
static func event_to_text(event: InputEvent) -> String:
	if event == null:
		return "(unbound)"
	if event is InputEventKey:
		var key_event := event as InputEventKey
		var code := key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
		return OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "Left Mouse"
			MOUSE_BUTTON_RIGHT: return "Right Mouse"
			MOUSE_BUTTON_MIDDLE: return "Middle Mouse"
			_: return "Mouse %d" % (event as InputEventMouseButton).button_index
	return event.as_text()


## Serialize keyboard/mouse remaps for saving (ConfigFile-friendly dictionary).
func get_remaps() -> Dictionary:
	var out := {}
	for action: String in REMAPPABLE:
		var e := get_primary_event(action)
		if e is InputEventKey:
			out[action] = {"key": (e as InputEventKey).physical_keycode}
		elif e is InputEventMouseButton:
			out[action] = {"mouse": (e as InputEventMouseButton).button_index}
	return out


## Applies remaps produced by get_remaps().
func apply_remaps(remaps: Dictionary) -> void:
	for action: String in remaps:
		if InputMap.has_action(action):
			remap_action(action, make_event(remaps[action]))


## Helper: read a "look" vector from the right stick (mouse look is event-based).
static func get_look_vector() -> Vector2:
	return Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
