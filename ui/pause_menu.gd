class_name PauseMenu
extends CanvasLayer
## Drop-in pause menu. Add pause_menu.tscn to any scene; Esc / Start toggles it.
##
## How pausing works in Godot:
##   get_tree().paused = true  stops every node whose process_mode is
##   PROCESS_MODE_PAUSABLE (the default, inherited from the root). Physics stops too.
##   This menu sets PROCESS_MODE_ALWAYS (in the .tscn) so it keeps running.
##   Use PROCESS_MODE_WHEN_PAUSED for things that should ONLY run while paused.

signal paused_changed(is_paused: bool)

var _saved_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _main: VBoxContainer
var _settings: SettingsMenu

@onready var _root: Control = $Root


func _ready() -> void:
	_root.visible = false
	_main = $Root/Center/Panel/Margin/Main
	$Root/Center/Panel/Margin/Main/Resume.pressed.connect(set_paused.bind(false))
	$Root/Center/Panel/Margin/Main/Settings.pressed.connect(_open_settings)
	$Root/Center/Panel/Margin/Main/MainMenu.pressed.connect(_go_to_menu)
	$Root/Center/Panel/Margin/Main/Quit.pressed.connect(get_tree().quit)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if _settings and _settings.visible:
			_close_settings()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	if value == get_tree().paused:
		return
	get_tree().paused = value
	_root.visible = value
	if value:
		_saved_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		$Root/Center/Panel/Margin/Main/Resume.grab_focus()
	else:
		Input.mouse_mode = _saved_mouse_mode
		if _settings:
			_close_settings()
	paused_changed.emit(value)


func _open_settings() -> void:
	if _settings == null:
		_settings = SettingsMenu.new()
		_settings.back_pressed.connect(_close_settings)
		$Root/Center/Panel/Margin.add_child(_settings)
	_main.visible = false
	_settings.visible = true


func _close_settings() -> void:
	_settings.visible = false
	_main.visible = true
	$Root/Center/Panel/Margin/Main/Settings.grab_focus()


func _go_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneLoader.change_scene(DemoOverlay.MENU_SCENE)
