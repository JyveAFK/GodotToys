class_name SettingsMenu
extends VBoxContainer
## Reusable settings UI built in code, backed by the Settings autoload.
## Tabs: Audio, Video, Controls (key remapping), Gameplay.
##
##   var nodMenu := SettingsMenu.new()
##   nodMenu.back_pressed.connect(...)
##   add_child(nodMenu)
##
## Remapping flow: click an action's button -> it shows "Press a key..." ->
## the next key/mouse press in _input() becomes the new binding (Esc cancels).

signal back_pressed

var _strWaitingAction: StringName = &""
var _nodWaitingButton: Button
var _dicRemapButtons := {}  # action -> Button


func _ready() -> void:
	custom_minimum_size = Vector2(520, 420)
	add_theme_constant_override("separation", 10)
	var nodTitle := Label.new()
	nodTitle.text = "Settings"
	nodTitle.add_theme_font_size_override("font_size", 26)
	add_child(nodTitle)

	var nodTabs := TabContainer.new()
	nodTabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(nodTabs)
	nodTabs.add_child(_build_audio_tab())
	nodTabs.add_child(_build_video_tab())
	nodTabs.add_child(_build_controls_tab())
	nodTabs.add_child(_build_gameplay_tab())

	var nodRow := HBoxContainer.new()
	var nodReset := Button.new()
	nodReset.text = "Reset all to defaults"
	nodReset.pressed.connect(_on_reset_all)
	nodRow.add_child(nodReset)
	var nodSpacer := Control.new()
	nodSpacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nodRow.add_child(nodSpacer)
	var nodBack := Button.new()
	nodBack.text = "Back"
	nodBack.pressed.connect(back_pressed.emit)
	nodRow.add_child(nodBack)
	add_child(nodRow)
	InputSetup.action_remapped.connect(func(_strAction: StringName, _resInputEvent: InputEvent) -> void: _refresh_remap_buttons())


# --- Tabs ---------------------------------------------------------------


func _build_audio_tab() -> Control:
	var nodGrid := _make_grid("Audio")
	_add_slider(nodGrid, "Master", "audio", "master_volume", 0.0, 1.0, 0.01)
	_add_slider(nodGrid, "Music", "audio", "music_volume", 0.0, 1.0, 0.01)
	_add_slider(nodGrid, "Effects", "audio", "sfx_volume", 0.0, 1.0, 0.01)
	var nodTest := Button.new()
	nodTest.text = "Play test sound"
	nodTest.pressed.connect(func() -> void: AudioManager.play_sfx(AudioManager.beep(660.0, 0.15)))
	nodGrid.add_child(Control.new())
	nodGrid.add_child(nodTest)
	return nodGrid.get_parent()


func _build_video_tab() -> Control:
	var nodGrid := _make_grid("Video")
	_add_check(nodGrid, "Fullscreen", "video", "fullscreen")
	_add_check(nodGrid, "V-Sync", "video", "vsync")
	_add_slider(nodGrid, "3D render scale", "video", "render_scale", 0.5, 1.0, 0.05)
	var nodFpsLabel := Label.new()
	nodFpsLabel.text = "Max FPS"
	nodGrid.add_child(nodFpsLabel)
	var nodFps := OptionButton.new()
	var intChoiceArray := [0, 30, 60, 120, 144, 240]
	for intFpsChoice: int in intChoiceArray:
		nodFps.add_item("Unlimited" if intFpsChoice == 0 else str(intFpsChoice), intFpsChoice)
	nodFps.select(maxi(intChoiceArray.find(int(Settings.get_value("video", "max_fps"))), 0))
	nodFps.item_selected.connect(func(intIndex: int) -> void: Settings.set_value("video", "max_fps", nodFps.get_item_id(intIndex)))
	nodGrid.add_child(nodFps)
	return nodGrid.get_parent()


func _build_gameplay_tab() -> Control:
	var nodGrid := _make_grid("Gameplay")
	_add_slider(nodGrid, "Mouse sensitivity", "gameplay", "mouse_sensitivity", 0.05, 1.0, 0.01)
	_add_check(nodGrid, "Invert Y", "gameplay", "invert_y")
	_add_slider(nodGrid, "Field of view", "gameplay", "camera_fov", 60.0, 110.0, 1.0)
	return nodGrid.get_parent()


func _build_controls_tab() -> Control:
	var nodGrid := _make_grid("Controls")
	for strAction: String in InputSetup.REMAPPABLE:
		var nodLabel := Label.new()
		nodLabel.text = strAction.capitalize()
		nodGrid.add_child(nodLabel)
		var nodButton := Button.new()
		nodButton.custom_minimum_size.x = 180
		nodButton.pressed.connect(_start_remap.bind(StringName(strAction), nodButton))
		nodGrid.add_child(nodButton)
		_dicRemapButtons[strAction] = nodButton
	_refresh_remap_buttons()
	return nodGrid.get_parent()


# --- Helpers ------------------------------------------------------------


func _make_grid(strTabName: String) -> GridContainer:
	var nodScroll := ScrollContainer.new()
	nodScroll.name = strTabName  # TabContainer uses the child's name as the tab title
	var nodGrid := GridContainer.new()
	nodGrid.columns = 2
	nodGrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nodGrid.add_theme_constant_override("h_separation", 16)
	nodScroll.add_child(nodGrid)
	return nodGrid


func _add_slider(nodGrid: GridContainer, strText: String, strSection: String, strKey: String,
		min_v: float, fltMaxV: float, fltStep: float) -> void:
	var nodLabel := Label.new()
	nodGrid.add_child(nodLabel)
	var nodSlider := HSlider.new()
	nodSlider.min_value = min_v
	nodSlider.max_value = fltMaxV
	nodSlider.step = fltStep
	nodSlider.custom_minimum_size.x = 220
	nodSlider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nodSlider.value = Settings.get_value(strSection, strKey)
	var objUpdateLabel := func(fltValue: float) -> void:
		nodLabel.text = "%s: %s" % [strText, ("%d%%" % roundi(fltValue * 100)) if fltMaxV <= 1.0 else str(snappedf(fltValue, fltStep))]
	objUpdateLabel.call(nodSlider.value)
	nodSlider.value_changed.connect(objUpdateLabel)
	# Save only when the user lets go, not on every pixel of drag.
	nodSlider.value_changed.connect(func(fltValue: float) -> void: Settings.set_value(strSection, strKey, fltValue, false))
	nodSlider.drag_ended.connect(func(_bolChanged: bool) -> void: Settings.save_settings())
	nodGrid.add_child(nodSlider)


func _add_check(nodGrid: GridContainer, strText: String, strSection: String, strKey: String) -> void:
	var nodLabel := Label.new()
	nodLabel.text = strText
	nodGrid.add_child(nodLabel)
	var nodCheck := CheckButton.new()
	nodCheck.button_pressed = Settings.get_value(strSection, strKey)
	nodCheck.toggled.connect(func(bolOn: bool) -> void: Settings.set_value(strSection, strKey, bolOn))
	nodGrid.add_child(nodCheck)


func _start_remap(strAction: StringName, nodButton: Button) -> void:
	_strWaitingAction = strAction
	_nodWaitingButton = nodButton
	nodButton.text = "Press a key... (Esc cancels)"


## _input (not _unhandled_input) so we see the key before anything else uses it.
func _input(resEvent: InputEvent) -> void:
	if _strWaitingAction == &"" or not is_visible_in_tree():
		return
	var bolAccept := false
	if resEvent is InputEventKey and resEvent.pressed and not resEvent.echo:
		if (resEvent as InputEventKey).physical_keycode == KEY_ESCAPE:
			_strWaitingAction = &""
			_refresh_remap_buttons()
			get_viewport().set_input_as_handled()
			return
		bolAccept = true
	elif resEvent is InputEventMouseButton and resEvent.pressed:
		bolAccept = true
	if not bolAccept:
		return
	get_viewport().set_input_as_handled()
	var resNewEvent: InputEvent
	if resEvent is InputEventKey:
		var resInputEventKey := InputEventKey.new()
		resInputEventKey.physical_keycode = (resEvent as InputEventKey).physical_keycode
		resNewEvent = resInputEventKey
	else:
		var resInputEventMouseButton := InputEventMouseButton.new()
		resInputEventMouseButton.button_index = (resEvent as InputEventMouseButton).button_index
		resNewEvent = resInputEventMouseButton
	InputSetup.remap_action(_strWaitingAction, resNewEvent)
	_strWaitingAction = &""
	Settings.save_settings()


func _refresh_remap_buttons() -> void:
	for strAction: String in _dicRemapButtons:
		var nodButton: Button = _dicRemapButtons[strAction]
		nodButton.text = InputSetup.event_to_text(InputSetup.get_primary_event(strAction))


func _on_reset_all() -> void:
	Settings.reset_to_defaults()
	# Rebuild so every control shows the default value again.
	for nodNode in get_children():
		nodNode.queue_free()
	_dicRemapButtons.clear()
	_ready.call_deferred()
