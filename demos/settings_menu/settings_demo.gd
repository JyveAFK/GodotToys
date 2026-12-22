extends Control
## Settings demo: the reusable SettingsMenu (ui/settings_menu.gd) plus a live
## view of user://settings.cfg so you can see ConfigFile's format.

var _nodFileView := TextEdit.new()


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.11, 0.12, 0.15)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)
	var nodRow := HBoxContainer.new()
	nodRow.position = Vector2(30, 80)
	nodRow.add_theme_constant_override("separation", 30)
	add_child(nodRow)
	var nodMenu := SettingsMenu.new()
	nodMenu.back_pressed.connect(func() -> void: SceneLoader.change_scene(DemoOverlay.MENU_SCENE))
	nodRow.add_child(nodMenu)
	var nodRight := VBoxContainer.new()
	nodRow.add_child(nodRight)
	var nodTitle := Label.new()
	nodTitle.text = "user://settings.cfg (ConfigFile)"
	nodRight.add_child(nodTitle)
	_nodFileView.custom_minimum_size = Vector2(560, 560)
	_nodFileView.editable = false
	nodRight.add_child(_nodFileView)
	EventBus.settings_changed.connect(_refresh)
	InputSetup.action_remapped.connect(func(_strAction: StringName, _resEvent: InputEvent) -> void: _refresh.call_deferred())
	_refresh()
	DemoOverlay.set_help("Changes apply immediately and are saved to user://settings.cfg. Remap a key, then check the FPS demo.")


func _refresh() -> void:
	Settings.save_settings()
	_nodFileView.text = FileAccess.get_file_as_string(Settings.PATH)
