extends Control
## Tweens & AnimationPlayer.
##
## Left: easing gallery - one box per Tween.TransitionType, all animated with
## the same duration so you can compare curves.
## Right: common recipes (sequence, parallel, loop, callback, method tween,
## await) and an AnimationPlayer whose Animation is built entirely in code.

const TRANS_NAMES := ["LINEAR", "SINE", "QUINT", "QUART", "QUAD", "EXPO", "ELASTIC", "CUBIC", "CIRC", "BOUNCE", "BACK", "SPRING"]

var _nodGalleryArray: Array[ColorRect] = []
var _intEase := Tween.EASE_IN_OUT
var _nodHero := ColorRect.new()
var _nodCounter := Label.new()
var _nodAnimBox := ColorRect.new()
var _nodAnimPlayer := AnimationPlayer.new()


func _ready() -> void:
	var nodBg := ColorRect.new()
	nodBg.color = Color(0.1, 0.1, 0.13)
	nodBg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodBg)

	# --- Easing gallery ---
	for intIndex in TRANS_NAMES.size():
		var nodLabel := Label.new()
		nodLabel.text = TRANS_NAMES[intIndex]
		nodLabel.position = Vector2(20, 90 + intIndex * 40)
		add_child(nodLabel)
		var nodColorRect := ColorRect.new()
		nodColorRect.color = Color.from_hsv(intIndex / 12.0, 0.6, 0.95)
		nodColorRect.size = Vector2(24, 24)
		nodColorRect.position = Vector2(110, 90 + intIndex * 40)
		add_child(nodColorRect)
		_nodGalleryArray.append(nodColorRect)
	var nodEasePick := OptionButton.new()
	for strEaseName: String in ["EASE_IN", "EASE_OUT", "EASE_IN_OUT", "EASE_OUT_IN"]:
		nodEasePick.add_item(strEaseName)
	nodEasePick.select(2)
	nodEasePick.position = Vector2(110, 580)
	nodEasePick.item_selected.connect(func(intIndex: int) -> void: _intEase = intIndex as Tween.EaseType)
	add_child(nodEasePick)
	var nodRun := Button.new()
	nodRun.text = "Run gallery"
	nodRun.position = Vector2(280, 580)
	nodRun.pressed.connect(_run_gallery)
	add_child(nodRun)

	# --- Recipes ---
	_nodHero.size = Vector2(60, 60)
	_nodHero.pivot_offset = _nodHero.size / 2.0
	_nodHero.position = Vector2(760, 200)
	_nodHero.color = Color(0.95, 0.6, 0.25)
	add_child(_nodHero)
	_nodCounter.position = Vector2(760, 120)
	_nodCounter.add_theme_font_size_override("font_size", 28)
	add_child(_nodCounter)
	var nodButtons := VBoxContainer.new()
	nodButtons.position = Vector2(560, 90)
	add_child(nodButtons)
	_btn(nodButtons, "Sequence", _sequence)
	_btn(nodButtons, "Parallel", _parallel)
	_btn(nodButtons, "Loop x3 + callback", _loop)
	_btn(nodButtons, "tween_method (counter)", _method)
	_btn(nodButtons, "await + chain()", _await_demo)
	_btn(nodButtons, "Button juice (hover me)", func() -> void: pass).mouse_entered.connect(_juice.bind(nodButtons.get_child(-1)))
	_btn(nodButtons, "Play AnimationPlayer", func() -> void: _nodAnimPlayer.play(&"demo/bounce"))

	_nodAnimBox.name = "AnimBox"  # tracks address nodes by name, so give it a fixed one
	_nodAnimBox.size = Vector2(50, 50)
	_nodAnimBox.position = Vector2(760, 480)
	_nodAnimBox.color = Color(0.4, 0.8, 1.0)
	add_child(_nodAnimBox)
	add_child(_nodAnimPlayer)
	_build_animation()
	DemoOverlay.set_help("Click the buttons. Every recipe is a few lines in tweens_demo.gd.")


func _btn(nodParent: Node, strText: String, objCallable: Callable) -> Button:
	var nodButton := Button.new()
	nodButton.text = strText
	nodButton.pressed.connect(objCallable)
	nodButton.custom_minimum_size.x = 180
	nodParent.add_child(nodButton)
	return nodButton


func _run_gallery() -> void:
	for intIndex in _nodGalleryArray.size():
		var nodColorRect := _nodGalleryArray[intIndex]
		nodColorRect.position.x = 110
		var objTween := create_tween()
		objTween.tween_property(nodColorRect, "position:x", 480.0, 1.5).set_trans(intIndex as Tween.TransitionType).set_ease(_intEase)


func _reset_hero() -> void:
	_nodHero.position = Vector2(760, 200)
	_nodHero.rotation = 0
	_nodHero.scale = Vector2.ONE
	_nodHero.modulate = Color.WHITE


## Steps run one after another (the default).
func _sequence() -> void:
	_reset_hero()
	var objTween := create_tween()
	objTween.tween_property(_nodHero, "position:x", 1000.0, 0.5).set_trans(Tween.TRANS_QUAD)
	objTween.tween_property(_nodHero, "position:y", 350.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	objTween.tween_property(_nodHero, "position", Vector2(760, 200), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)


## set_parallel() (or .parallel() per step) runs steps at the same time.
func _parallel() -> void:
	_reset_hero()
	var objTween := create_tween().set_parallel()
	objTween.tween_property(_nodHero, "rotation", TAU, 0.8)
	objTween.tween_property(_nodHero, "scale", Vector2(1.8, 1.8), 0.4).set_trans(Tween.TRANS_BACK)
	objTween.tween_property(_nodHero, "modulate", Color(0.4, 1, 0.6), 0.8)
	objTween.chain().tween_property(_nodHero, "scale", Vector2.ONE, 0.3)  # chain() = back to sequential


func _loop() -> void:
	_reset_hero()
	var objTween := create_tween().set_loops(3)
	objTween.tween_property(_nodHero, "position:y", 150.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	objTween.tween_property(_nodHero, "position:y", 200.0, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	objTween.finished.connect(func() -> void: AudioManager.play_sfx(AudioManager.beep(880.0, 0.1)))
	objTween.loop_finished.connect(func(intCount: int) -> void: _nodCounter.text = "loop %d" % (intCount + 1))


## tween_method calls a function with the interpolated value - for things that
## aren't properties (a score counter, a shader parameter, a sound).
func _method() -> void:
	create_tween().tween_method(func(intValue: int) -> void: _nodCounter.text = "Score: %d" % intValue, 0, 12345, 1.5) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


## Tweens are awaitable: write timed sequences as straight-line code.
func _await_demo() -> void:
	_reset_hero()
	_nodCounter.text = "3..."
	await create_tween().tween_property(_nodHero, "scale", Vector2(0.6, 0.6), 0.4).finished
	_nodCounter.text = "2..."
	await create_tween().tween_property(_nodHero, "scale", Vector2(1.4, 1.4), 0.4).finished
	_nodCounter.text = "1..."
	await get_tree().create_timer(0.4).timeout
	_nodCounter.text = "Go!"
	await create_tween().tween_property(_nodHero, "position:x", 1100.0, 0.3).finished
	_reset_hero()


func _juice(nodButton: Button) -> void:
	nodButton.pivot_offset = nodButton.size / 2.0
	var objTween := create_tween()
	objTween.tween_property(nodButton, "scale", Vector2(1.08, 1.08), 0.08)
	objTween.tween_property(nodButton, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)


## AnimationPlayer: keyframed tracks, normally authored in the Animation panel.
## Built here in code to show the structure: Library -> Animation -> tracks -> keys.
func _build_animation() -> void:
	var resAnim := Animation.new()
	resAnim.length = 1.2
	var intPos := resAnim.add_track(Animation.TYPE_VALUE)
	# Track paths are relative to the AnimationPlayer's root_node (its parent by default).
	resAnim.track_set_path(intPos, NodePath("%s:position" % _nodAnimBox.name))
	resAnim.track_insert_key(intPos, 0.0, Vector2(760, 480))
	resAnim.track_insert_key(intPos, 0.4, Vector2(900, 400))
	resAnim.track_insert_key(intPos, 0.8, Vector2(1040, 480))
	resAnim.track_insert_key(intPos, 1.2, Vector2(760, 480))
	resAnim.track_set_interpolation_type(intPos, Animation.INTERPOLATION_CUBIC)
	var intCol := resAnim.add_track(Animation.TYPE_VALUE)
	resAnim.track_set_path(intCol, NodePath("%s:color" % _nodAnimBox.name))
	resAnim.track_insert_key(intCol, 0.0, Color(0.4, 0.8, 1.0))
	resAnim.track_insert_key(intCol, 0.6, Color(1.0, 0.4, 0.6))
	resAnim.track_insert_key(intCol, 1.2, Color(0.4, 0.8, 1.0))
	# Method track: calls a function at a given time (footsteps, spawn effects...).
	var intMethodTrack := resAnim.add_track(Animation.TYPE_METHOD)
	resAnim.track_set_path(intMethodTrack, NodePath("."))  # "." = the root node itself (this demo)
	resAnim.track_insert_key(intMethodTrack, 0.8, {"method": &"_on_anim_event", "args": ["landed"]})
	var resLib := AnimationLibrary.new()
	resLib.add_animation(&"bounce", resAnim)
	_nodAnimPlayer.add_animation_library(&"demo", resLib)


func _on_anim_event(strWhat: String) -> void:
	_nodCounter.text = "Animation event: " + strWhat
