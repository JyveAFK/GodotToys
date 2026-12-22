extends Control
## Launcher: builds a button per entry in DemoRegistry.DEMOS, grouped by category.
## Shows building a whole UI from code with containers (no manual positioning).

var _description: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false

	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.12, 0.15)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var title := Label.new()
	title.text = "Godot Reference Project"
	title.add_theme_font_size_override("font_size", 34)
	root.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Godot %s - pick a demo. F1 returns here from any demo, F3 toggles the debug overlay." % Engine.get_version_info().string
	subtitle.modulate = Color(1, 1, 1, 0.7)
	root.add_child(subtitle)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	scroll.add_child(columns)

	var by_category := {}
	for demo in DemoRegistry.DEMOS:
		if not by_category.has(demo.category):
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var header := Label.new()
			header.text = demo.category
			header.add_theme_font_size_override("font_size", 22)
			header.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
			col.add_child(header)
			columns.add_child(col)
			by_category[demo.category] = col
		var button := Button.new()
		button.text = demo.name
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = demo.description
		button.pressed.connect(SceneLoader.change_scene.bind(demo.path))
		button.mouse_entered.connect(func() -> void: _description.text = demo.description)
		button.focus_entered.connect(func() -> void: _description.text = demo.description)
		(by_category[demo.category] as VBoxContainer).add_child(button)

	_description = Label.new()
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size.y = 48
	_description.text = "Hover a demo to see what it shows. Every script is commented - read the code!"
	root.add_child(_description)

	var quit := Button.new()
	quit.text = "Quit"
	quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	quit.pressed.connect(get_tree().quit)
	root.add_child(quit)

	# Give keyboard/gamepad users a starting focus.
	var first := columns.get_child(0).get_child(1) as Button
	first.grab_focus.call_deferred()
