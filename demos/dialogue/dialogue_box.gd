class_name DialogueBox
extends PanelContainer
## Bottom-of-screen dialogue UI for a DialogueRunner.
##
## Typewriter effect: set the full text once, then animate `visible_ratio`
## (or visible_characters) with a Tween. Pressing accept while typing skips
## to the end; pressing again advances. Choices become buttons.

@export var fltCharactersPerSecond := 45.0

var objRunner: DialogueRunner

var _nodSpeaker := Label.new()
var _nodText := RichTextLabel.new()
var _nodChoices := VBoxContainer.new()
var _nodHint := Label.new()
var _objTween: Tween
var _bolHasChoices := false


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -230
	offset_left = 40
	offset_right = -40
	offset_bottom = -20
	var resStyle := StyleBoxFlat.new()
	resStyle.bg_color = Color(0.06, 0.07, 0.1, 0.92)
	resStyle.set_border_width_all(2)
	resStyle.border_color = Color(0.5, 0.6, 0.8)
	resStyle.set_corner_radius_all(6)
	resStyle.set_content_margin_all(16)
	add_theme_stylebox_override("panel", resStyle)
	var nodVBoxContainer := VBoxContainer.new()
	add_child(nodVBoxContainer)
	_nodSpeaker.add_theme_font_size_override("font_size", 20)
	_nodSpeaker.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	nodVBoxContainer.add_child(_nodSpeaker)
	_nodText.bbcode_enabled = true
	_nodText.fit_content = true
	_nodText.add_theme_font_size_override("normal_font_size", 18)
	nodVBoxContainer.add_child(_nodText)
	nodVBoxContainer.add_child(_nodChoices)
	_nodHint.text = "[Space / Enter / click] continue"
	_nodHint.modulate.a = 0.5
	_nodHint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nodVBoxContainer.add_child(_nodHint)


func bind(objDialogueRunner: DialogueRunner) -> void:
	objRunner = objDialogueRunner
	objRunner.line_shown.connect(_show_line)
	objRunner.started.connect(func(_strId: StringName) -> void: visible = true)
	objRunner.finished.connect(func(_strId: StringName) -> void: visible = false)


func _show_line(strSpeaker: String, strText: String, strChoiceArray: Array[String]) -> void:
	_nodSpeaker.text = strSpeaker
	_nodText.text = strText
	_nodText.visible_ratio = 0.0
	for nodNode in _nodChoices.get_children():
		nodNode.queue_free()
	_bolHasChoices = not strChoiceArray.is_empty()
	_nodChoices.visible = false
	_nodHint.visible = false
	for intIndex in strChoiceArray.size():
		var nodButton := Button.new()
		nodButton.text = "%d. %s" % [intIndex + 1, strChoiceArray[intIndex]]
		nodButton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nodButton.pressed.connect(objRunner.choose.bind(intIndex))
		_nodChoices.add_child(nodButton)
	if _objTween:
		_objTween.kill()
	var fltDuration := strText.length() / fltCharactersPerSecond
	_objTween = create_tween()
	_objTween.tween_property(_nodText, "visible_ratio", 1.0, fltDuration)
	_objTween.tween_callback(_on_typed)


func _on_typed() -> void:
	_nodChoices.visible = _bolHasChoices
	_nodHint.visible = not _bolHasChoices
	if _bolHasChoices:
		(_nodChoices.get_child(0) as Button).grab_focus()


func is_typing() -> bool:
	return _objTween != null and _objTween.is_running()


func _unhandled_input(resEvent: InputEvent) -> void:
	if not visible:
		return
	var bolAccept: bool = resEvent.is_action_pressed(&"ui_accept") or resEvent.is_action_pressed(&"jump") \
		or (resEvent is InputEventMouseButton and resEvent.pressed and (resEvent as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if bolAccept:
		get_viewport().set_input_as_handled()
		if is_typing():
			_objTween.kill()
			_nodText.visible_ratio = 1.0
			_on_typed()
		elif not _bolHasChoices:
			objRunner.advance()
	# Number keys pick choices.
	elif resEvent is InputEventKey and resEvent.pressed and _bolHasChoices and not is_typing():
		var intKey := (resEvent as InputEventKey).keycode - KEY_1
		if intKey >= 0 and intKey < _nodChoices.get_child_count():
			get_viewport().set_input_as_handled()
			objRunner.choose(intKey)
