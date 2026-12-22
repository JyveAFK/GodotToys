extends Node
## Player settings stored in user://settings.cfg - autoloaded as `Settings`.
##
## Shows the ConfigFile pattern: an INI-like file that is perfect for settings
## (human-editable, typed values, sections). Use JSON or binary for save games.
##
## Read:   Settings.fltMouseSensitivity
## Write:  Settings.set_value("audio", "music_volume", 0.5)  -> applies + saves
##
## Where is user://?  Windows: %APPDATA%\Godot\app_userdata\<project name>
##                    Linux:   ~/.local/share/godot/app_userdata/<project name>

const PATH := "user://settings.cfg"

## Defaults per section. Anything missing in the file falls back to these.
const DEFAULTS := {
	"audio": {"master_volume": 0.8, "music_volume": 0.7, "sfx_volume": 0.8},
	"video": {"fullscreen": false, "vsync": true, "render_scale": 1.0, "max_fps": 0},
	"gameplay": {"mouse_sensitivity": 0.25, "invert_y": false, "camera_fov": 75.0},
}

var _objConfig := ConfigFile.new()

# Convenience accessors, typed so callers get autocomplete.
var fltMouseSensitivity: float:
	get: return get_value("gameplay", "mouse_sensitivity")
var bolInvertY: bool:
	get: return get_value("gameplay", "invert_y")
var fltCameraFov: float:
	get: return get_value("gameplay", "camera_fov")


func _ready() -> void:
	load_settings()
	# Wait one frame so the AudioManager has created its buses.
	apply_all.call_deferred()


func get_value(strSection: String, strKey: String) -> Variant:
	return _objConfig.get_value(strSection, strKey, DEFAULTS[strSection][strKey])


func set_value(strSection: String, strKey: String, objValue: Variant, bolSaveNow := true) -> void:
	_objConfig.set_value(strSection, strKey, objValue)
	_apply(strSection, strKey, objValue)
	if bolSaveNow:
		save_settings()
	EventBus.settings_changed.emit()


func load_settings() -> void:
	var intErr := _objConfig.load(PATH)
	if intErr != OK and intErr != ERR_FILE_NOT_FOUND:
		push_warning("Settings: could not read %s (%s), using defaults" % [PATH, error_string(intErr)])
	# Input remaps live in their own section.
	if _objConfig.has_section("input"):
		var dicRemaps := {}
		for strAction in _objConfig.get_section_keys("input"):
			dicRemaps[strAction] = _objConfig.get_value("input", strAction)
		InputSetup.apply_remaps(dicRemaps)


func save_settings() -> void:
	var dicRemaps := InputSetup.get_remaps()
	if _objConfig.has_section("input"):
		_objConfig.erase_section("input")
	for strAction: String in dicRemaps:
		_objConfig.set_value("input", strAction, dicRemaps[strAction])
	var intErr := _objConfig.save(PATH)
	if intErr != OK:
		push_error("Settings: failed to save (%s)" % error_string(intErr))


func reset_to_defaults() -> void:
	_objConfig = ConfigFile.new()
	InputSetup.reset_to_defaults()
	apply_all()
	save_settings()
	EventBus.settings_changed.emit()


func apply_all() -> void:
	for strSection: String in DEFAULTS:
		for strKey: String in DEFAULTS[strSection]:
			_apply(strSection, strKey, get_value(strSection, strKey))


func _apply(strSection: String, strKey: String, objValue: Variant) -> void:
	match [strSection, strKey]:
		["audio", "master_volume"]:
			_set_bus_volume("Master", objValue)
		["audio", "music_volume"]:
			_set_bus_volume("Music", objValue)
		["audio", "sfx_volume"]:
			_set_bus_volume("SFX", objValue)
		["video", "fullscreen"]:
			# Changing window mode isn't possible in headless/embedded runs; guard it.
			if DisplayServer.get_name() != "headless":
				var intMode := DisplayServer.WINDOW_MODE_FULLSCREEN if objValue else DisplayServer.WINDOW_MODE_WINDOWED
				DisplayServer.window_set_mode(intMode)
		["video", "vsync"]:
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(
					DisplayServer.VSYNC_ENABLED if objValue else DisplayServer.VSYNC_DISABLED)
		["video", "render_scale"]:
			# Renders 3D at a lower resolution and upscales: a cheap performance knob.
			get_viewport().scaling_3d_scale = objValue
		["video", "max_fps"]:
			Engine.max_fps = objValue


## Volume is stored linear 0..1 (nice for sliders) and converted to decibels.
func _set_bus_volume(strBusName: String, fltLinear: float) -> void:
	var intIdx := AudioServer.get_bus_index(strBusName)
	if intIdx == -1:
		return
	AudioServer.set_bus_volume_db(intIdx, linear_to_db(maxf(fltLinear, 0.0001)))
	AudioServer.set_bus_mute(intIdx, fltLinear <= 0.001)
