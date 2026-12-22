class_name SettingsMenu
extends VBoxContainer
## Reusable settings UI built in code, backed by the Settings autoload.
## Tabs: Audio, Video, Controls (key remapping), Gameplay.
##
##   var menu := SettingsMenu.new()
##   menu.back_pressed.connect(...)
##   add_child(menu)
##
## Remapping flow: click an action's button -> it shows "Press a key..." ->
## the next key/mouse press in _input() becomes the new binding (Esc cancels).

signal back_pressed

var _waiting_action: StringName = &""
var _waiting_button: Button
var _remap_buttons := {}  # action -> Button


func _ready() -> void:
	custom_minimum_size = Vector2(520, 420)
	add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(tabs)
	tabs.add_child(_build_audio_tab())
	tabs.add_child(_build_video_tab())
	tabs.add_child(_build_controls_tab())
	tabs.add_child(_build_gameplay_tab())

	var row := HBoxContainer.new()
	var reset := Button.new()
	reset.text = "Reset all to defaults"
	reset.pressed.connect(_on_reset_all)
	row.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(back_pressed.emit)
	row.add_child(back)
	add_child(row)
	InputSetup.action_remapped.connect(func(_a: StringName, _e: InputEvent) -> void: _refresh_remap_buttons())


# --- Tabs ---------------------------------------------------------------


func _build_audio_tab() -> Control:
	var grid := _make_grid("Audio")
	_add_slider(grid, "Master", "audio", "master_volume", 0.0, 1.0, 0.01)
	_add_slider(grid, "Music", "audio", "music_volume", 0.0, 1.0, 0.01)
	_add_slider(grid, "Effects", "audio", "sfx_volume", 0.0, 1.0, 0.01)
	var test := Button.new()
	test.text = "Play test sound"
	test.pressed.connect(func() -> void: AudioManager.play_sfx(AudioManager.beep(660.0, 0.15)))
	grid.add_child(Control.new())
	grid.add_child(test)
	return grid.get_parent()


func _build_video_tab() -> Control:
	var grid := _make_grid("Video")
	_add_check(grid, "Fullscreen", "video", "fullscreen")
	_add_check(grid, "V-Sync", "video", "vsync")
	_add_slider(grid, "3D render scale", "video", "render_scale", 0.5, 1.0, 0.05)
	var fps_label := Label.new()
	fps_label.text = "Max FPS"
	grid.add_child(fps_label)
	var fps := OptionButton.new()
	var choices := [0, 30, 60, 120, 144, 240]
	for c: int in choices:
		fps.add_item("Unlimited" if c == 0 else str(c), c)
	fps.select(maxi(choices.find(int(Settings.get_value("video", "max_fps"))), 0))
	fps.item_selected.connect(func(i: int) -> void: Settings.set_value("video", "max_fps", fps.get_item_id(i)))
	grid.add_child(fps)
	return grid.get_parent()


func _build_gameplay_tab() -> Control:
	var grid := _make_grid("Gameplay")
	_add_slider(grid, "Mouse sensitivity", "gameplay", "mouse_sensitivity", 0.05, 1.0, 0.01)
	_add_check(grid, "Invert Y", "gameplay", "invert_y")
	_add_slider(grid, "Field of view", "gameplay", "camera_fov", 60.0, 110.0, 1.0)
	return grid.get_parent()


func _build_controls_tab() -> Control:
	var grid := _make_grid("Controls")
	for action: String in InputSetup.REMAPPABLE:
		var label := Label.new()
		label.text = action.capitalize()
		grid.add_child(label)
		var button := Button.new()
		button.custom_minimum_size.x = 180
		button.pressed.connect(_start_remap.bind(StringName(action), button))
		grid.add_child(button)
		_remap_buttons[action] = button
	_refresh_remap_buttons()
	return grid.get_parent()


# --- Helpers ------------------------------------------------------------


func _make_grid(tab_name: String) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name  # TabContainer uses the child's name as the tab title
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	scroll.add_child(grid)
	return grid


func _add_slider(grid: GridContainer, text: String, section: String, key: String,
		min_v: float, max_v: float, step: float) -> void:
	var label := Label.new()
	grid.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.custom_minimum_size.x = 220
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = Settings.get_value(section, key)
	var update_label := func(v: float) -> void:
		label.text = "%s: %s" % [text, ("%d%%" % roundi(v * 100)) if max_v <= 1.0 else str(snappedf(v, step))]
	update_label.call(slider.value)
	slider.value_changed.connect(update_label)
	# Save only when the user lets go, not on every pixel of drag.
	slider.value_changed.connect(func(v: float) -> void: Settings.set_value(section, key, v, false))
	slider.drag_ended.connect(func(_changed: bool) -> void: Settings.save_settings())
	grid.add_child(slider)


func _add_check(grid: GridContainer, text: String, section: String, key: String) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	var check := CheckButton.new()
	check.button_pressed = Settings.get_value(section, key)
	check.toggled.connect(func(on: bool) -> void: Settings.set_value(section, key, on))
	grid.add_child(check)


func _start_remap(action: StringName, button: Button) -> void:
	_waiting_action = action
	_waiting_button = button
	button.text = "Press a key... (Esc cancels)"


## _input (not _unhandled_input) so we see the key before anything else uses it.
func _input(event: InputEvent) -> void:
	if _waiting_action == &"" or not is_visible_in_tree():
		return
	var accept := false
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_waiting_action = &""
			_refresh_remap_buttons()
			get_viewport().set_input_as_handled()
			return
		accept = true
	elif event is InputEventMouseButton and event.pressed:
		accept = true
	if not accept:
		return
	get_viewport().set_input_as_handled()
	var new_event: InputEvent
	if event is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = (event as InputEventKey).physical_keycode
		new_event = k
	else:
		var m := InputEventMouseButton.new()
		m.button_index = (event as InputEventMouseButton).button_index
		new_event = m
	InputSetup.remap_action(_waiting_action, new_event)
	_waiting_action = &""
	Settings.save_settings()


func _refresh_remap_buttons() -> void:
	for action: String in _remap_buttons:
		var b: Button = _remap_buttons[action]
		b.text = InputSetup.event_to_text(InputSetup.get_primary_event(action))


func _on_reset_all() -> void:
	Settings.reset_to_defaults()
	# Rebuild so every control shows the default value again.
	for c in get_children():
		c.queue_free()
	_remap_buttons.clear()
	_ready.call_deferred()
