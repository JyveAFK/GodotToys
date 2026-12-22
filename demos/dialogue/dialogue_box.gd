class_name DialogueBox
extends PanelContainer
## Bottom-of-screen dialogue UI for a DialogueRunner.
##
## Typewriter effect: set the full text once, then animate `visible_ratio`
## (or visible_characters) with a Tween. Pressing accept while typing skips
## to the end; pressing again advances. Choices become buttons.

@export var characters_per_second := 45.0

var runner: DialogueRunner

var _speaker := Label.new()
var _text := RichTextLabel.new()
var _choices := VBoxContainer.new()
var _hint := Label.new()
var _tween: Tween
var _has_choices := false


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -230
	offset_left = 40
	offset_right = -40
	offset_bottom = -20
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.1, 0.92)
	style.set_border_width_all(2)
	style.border_color = Color(0.5, 0.6, 0.8)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16)
	add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	add_child(v)
	_speaker.add_theme_font_size_override("font_size", 20)
	_speaker.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	v.add_child(_speaker)
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.add_theme_font_size_override("normal_font_size", 18)
	v.add_child(_text)
	v.add_child(_choices)
	_hint.text = "[Space / Enter / click] continue"
	_hint.modulate.a = 0.5
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_hint)


func bind(r: DialogueRunner) -> void:
	runner = r
	runner.line_shown.connect(_show_line)
	runner.started.connect(func(_id: StringName) -> void: visible = true)
	runner.finished.connect(func(_id: StringName) -> void: visible = false)


func _show_line(speaker: String, text: String, choices: Array[String]) -> void:
	_speaker.text = speaker
	_text.text = text
	_text.visible_ratio = 0.0
	for c in _choices.get_children():
		c.queue_free()
	_has_choices = not choices.is_empty()
	_choices.visible = false
	_hint.visible = false
	for i in choices.size():
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, choices[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(runner.choose.bind(i))
		_choices.add_child(b)
	if _tween:
		_tween.kill()
	var duration := text.length() / characters_per_second
	_tween = create_tween()
	_tween.tween_property(_text, "visible_ratio", 1.0, duration)
	_tween.tween_callback(_on_typed)


func _on_typed() -> void:
	_choices.visible = _has_choices
	_hint.visible = not _has_choices
	if _has_choices:
		(_choices.get_child(0) as Button).grab_focus()


func is_typing() -> bool:
	return _tween != null and _tween.is_running()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var accept: bool = event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") \
		or (event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if accept:
		get_viewport().set_input_as_handled()
		if is_typing():
			_tween.kill()
			_text.visible_ratio = 1.0
			_on_typed()
		elif not _has_choices:
			runner.advance()
	# Number keys pick choices.
	elif event is InputEventKey and event.pressed and _has_choices and not is_typing():
		var n := (event as InputEventKey).keycode - KEY_1
		if n >= 0 and n < _choices.get_child_count():
			get_viewport().set_input_as_handled()
			runner.choose(n)
