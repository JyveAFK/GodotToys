extends Node
## Player settings stored in user://settings.cfg - autoloaded as `Settings`.
##
## Shows the ConfigFile pattern: an INI-like file that is perfect for settings
## (human-editable, typed values, sections). Use JSON or binary for save games.
##
## Read:   Settings.mouse_sensitivity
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

var _config := ConfigFile.new()

# Convenience accessors, typed so callers get autocomplete.
var mouse_sensitivity: float:
	get: return get_value("gameplay", "mouse_sensitivity")
var invert_y: bool:
	get: return get_value("gameplay", "invert_y")
var camera_fov: float:
	get: return get_value("gameplay", "camera_fov")


func _ready() -> void:
	load_settings()
	# Wait one frame so the AudioManager has created its buses.
	apply_all.call_deferred()


func get_value(section: String, key: String) -> Variant:
	return _config.get_value(section, key, DEFAULTS[section][key])


func set_value(section: String, key: String, value: Variant, save_now := true) -> void:
	_config.set_value(section, key, value)
	_apply(section, key, value)
	if save_now:
		save_settings()
	EventBus.settings_changed.emit()


func load_settings() -> void:
	var err := _config.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("Settings: could not read %s (%s), using defaults" % [PATH, error_string(err)])
	# Input remaps live in their own section.
	if _config.has_section("input"):
		var remaps := {}
		for action in _config.get_section_keys("input"):
			remaps[action] = _config.get_value("input", action)
		InputSetup.apply_remaps(remaps)


func save_settings() -> void:
	var remaps := InputSetup.get_remaps()
	if _config.has_section("input"):
		_config.erase_section("input")
	for action: String in remaps:
		_config.set_value("input", action, remaps[action])
	var err := _config.save(PATH)
	if err != OK:
		push_error("Settings: failed to save (%s)" % error_string(err))


func reset_to_defaults() -> void:
	_config = ConfigFile.new()
	InputSetup.reset_to_defaults()
	apply_all()
	save_settings()
	EventBus.settings_changed.emit()


func apply_all() -> void:
	for section: String in DEFAULTS:
		for key: String in DEFAULTS[section]:
			_apply(section, key, get_value(section, key))


func _apply(section: String, key: String, value: Variant) -> void:
	match [section, key]:
		["audio", "master_volume"]:
			_set_bus_volume("Master", value)
		["audio", "music_volume"]:
			_set_bus_volume("Music", value)
		["audio", "sfx_volume"]:
			_set_bus_volume("SFX", value)
		["video", "fullscreen"]:
			# Changing window mode isn't possible in headless/embedded runs; guard it.
			if DisplayServer.get_name() != "headless":
				var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED
				DisplayServer.window_set_mode(mode)
		["video", "vsync"]:
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(
					DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		["video", "render_scale"]:
			# Renders 3D at a lower resolution and upscales: a cheap performance knob.
			get_viewport().scaling_3d_scale = value
		["video", "max_fps"]:
			Engine.max_fps = value


## Volume is stored linear 0..1 (nice for sliders) and converted to decibels.
func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)
