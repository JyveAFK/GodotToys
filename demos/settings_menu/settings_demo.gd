extends Control
## Settings demo: the reusable SettingsMenu (ui/settings_menu.gd) plus a live
## view of user://settings.cfg so you can see ConfigFile's format.

var _file_view := TextEdit.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.12, 0.15)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.position = Vector2(30, 80)
	row.add_theme_constant_override("separation", 30)
	add_child(row)
	var menu := SettingsMenu.new()
	menu.back_pressed.connect(func() -> void: SceneLoader.change_scene(DemoOverlay.MENU_SCENE))
	row.add_child(menu)
	var right := VBoxContainer.new()
	row.add_child(right)
	var title := Label.new()
	title.text = "user://settings.cfg (ConfigFile)"
	right.add_child(title)
	_file_view.custom_minimum_size = Vector2(560, 560)
	_file_view.editable = false
	right.add_child(_file_view)
	EventBus.settings_changed.connect(_refresh)
	InputSetup.action_remapped.connect(func(_a: StringName, _e: InputEvent) -> void: _refresh.call_deferred())
	_refresh()
	DemoOverlay.set_help("Changes apply immediately and are saved to user://settings.cfg. Remap a key, then check the FPS demo.")


func _refresh() -> void:
	Settings.save_settings()
	_file_view.text = FileAccess.get_file_as_string(Settings.PATH)
