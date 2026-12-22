extends Control
## Launcher: builds a button per entry in DemoRegistry.DEMOS, grouped by category.
## Shows building a whole UI from code with containers (no manual positioning).

var _nodDescription: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false

	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.11, 0.12, 0.15)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)

	var nodMargin := MarginContainer.new()
	nodMargin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for strSide: String in ["left", "right", "top", "bottom"]:
		nodMargin.add_theme_constant_override("margin_" + strSide, 32)
	add_child(nodMargin)

	var nodRoot := VBoxContainer.new()
	nodRoot.add_theme_constant_override("separation", 12)
	nodMargin.add_child(nodRoot)

	var nodTitle := Label.new()
	nodTitle.text = "Godot Reference Project"
	nodTitle.add_theme_font_size_override("font_size", 34)
	nodRoot.add_child(nodTitle)

	var nodSubtitle := Label.new()
	nodSubtitle.text = "Godot %s - pick a demo. F1 returns here from any demo, F3 toggles the debug overlay." % Engine.get_version_info().string
	nodSubtitle.modulate = Color(1, 1, 1, 0.7)
	nodRoot.add_child(nodSubtitle)

	var nodScroll := ScrollContainer.new()
	nodScroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nodScroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nodRoot.add_child(nodScroll)

	var nodColumns := HBoxContainer.new()
	nodColumns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nodColumns.add_theme_constant_override("separation", 24)
	nodScroll.add_child(nodColumns)

	var dicByCategory := {}
	for dicDemo in DemoRegistry.DEMOS:
		if not dicByCategory.has(dicDemo.category):
			var nodCol := VBoxContainer.new()
			nodCol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var nodHeader := Label.new()
			nodHeader.text = dicDemo.category
			nodHeader.add_theme_font_size_override("font_size", 22)
			nodHeader.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
			nodCol.add_child(nodHeader)
			nodColumns.add_child(nodCol)
			dicByCategory[dicDemo.category] = nodCol
		var nodButton := Button.new()
		nodButton.text = dicDemo.name
		nodButton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nodButton.tooltip_text = dicDemo.description
		nodButton.pressed.connect(SceneLoader.change_scene.bind(dicDemo.path))
		nodButton.mouse_entered.connect(func() -> void: _nodDescription.text = dicDemo.description)
		nodButton.focus_entered.connect(func() -> void: _nodDescription.text = dicDemo.description)
		(dicByCategory[dicDemo.category] as VBoxContainer).add_child(nodButton)

	_nodDescription = Label.new()
	_nodDescription.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nodDescription.custom_minimum_size.y = 48
	_nodDescription.text = "Hover a demo to see what it shows. Every script is commented - read the code!"
	nodRoot.add_child(_nodDescription)

	var nodQuit := Button.new()
	nodQuit.text = "Quit"
	nodQuit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	nodQuit.pressed.connect(get_tree().quit)
	nodRoot.add_child(nodQuit)

	# Give keyboard/gamepad users a starting focus.
	var nodFirst := nodColumns.get_child(0).get_child(1) as Button
	nodFirst.grab_focus.call_deferred()
