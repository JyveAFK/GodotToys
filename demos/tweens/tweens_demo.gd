extends Control
## Tweens & AnimationPlayer.
##
## Left: easing gallery - one box per Tween.TransitionType, all animated with
## the same duration so you can compare curves.
## Right: common recipes (sequence, parallel, loop, callback, method tween,
## await) and an AnimationPlayer whose Animation is built entirely in code.

const TRANS_NAMES := ["LINEAR", "SINE", "QUINT", "QUART", "QUAD", "EXPO", "ELASTIC", "CUBIC", "CIRC", "BOUNCE", "BACK", "SPRING"]

var _gallery: Array[ColorRect] = []
var _ease := Tween.EASE_IN_OUT
var _hero := ColorRect.new()
var _counter := Label.new()
var _anim_box := ColorRect.new()
var _anim_player := AnimationPlayer.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# --- Easing gallery ---
	for i in TRANS_NAMES.size():
		var l := Label.new()
		l.text = TRANS_NAMES[i]
		l.position = Vector2(20, 90 + i * 40)
		add_child(l)
		var r := ColorRect.new()
		r.color = Color.from_hsv(i / 12.0, 0.6, 0.95)
		r.size = Vector2(24, 24)
		r.position = Vector2(110, 90 + i * 40)
		add_child(r)
		_gallery.append(r)
	var ease_pick := OptionButton.new()
	for e in ["EASE_IN", "EASE_OUT", "EASE_IN_OUT", "EASE_OUT_IN"]:
		ease_pick.add_item(e)
	ease_pick.select(2)
	ease_pick.position = Vector2(110, 580)
	ease_pick.item_selected.connect(func(i: int) -> void: _ease = i as Tween.EaseType)
	add_child(ease_pick)
	var run := Button.new()
	run.text = "Run gallery"
	run.position = Vector2(280, 580)
	run.pressed.connect(_run_gallery)
	add_child(run)

	# --- Recipes ---
	_hero.size = Vector2(60, 60)
	_hero.pivot_offset = _hero.size / 2.0
	_hero.position = Vector2(760, 200)
	_hero.color = Color(0.95, 0.6, 0.25)
	add_child(_hero)
	_counter.position = Vector2(760, 120)
	_counter.add_theme_font_size_override("font_size", 28)
	add_child(_counter)
	var buttons := VBoxContainer.new()
	buttons.position = Vector2(560, 90)
	add_child(buttons)
	_btn(buttons, "Sequence", _sequence)
	_btn(buttons, "Parallel", _parallel)
	_btn(buttons, "Loop x3 + callback", _loop)
	_btn(buttons, "tween_method (counter)", _method)
	_btn(buttons, "await + chain()", _await_demo)
	_btn(buttons, "Button juice (hover me)", func() -> void: pass).mouse_entered.connect(_juice.bind(buttons.get_child(-1)))
	_btn(buttons, "Play AnimationPlayer", func() -> void: _anim_player.play(&"demo/bounce"))

	_anim_box.name = "AnimBox"  # tracks address nodes by name, so give it a fixed one
	_anim_box.size = Vector2(50, 50)
	_anim_box.position = Vector2(760, 480)
	_anim_box.color = Color(0.4, 0.8, 1.0)
	add_child(_anim_box)
	add_child(_anim_player)
	_build_animation()
	DemoOverlay.set_help("Click the buttons. Every recipe is a few lines in tweens_demo.gd.")


func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	b.custom_minimum_size.x = 180
	parent.add_child(b)
	return b


func _run_gallery() -> void:
	for i in _gallery.size():
		var r := _gallery[i]
		r.position.x = 110
		var t := create_tween()
		t.tween_property(r, "position:x", 480.0, 1.5).set_trans(i as Tween.TransitionType).set_ease(_ease)


func _reset_hero() -> void:
	_hero.position = Vector2(760, 200)
	_hero.rotation = 0
	_hero.scale = Vector2.ONE
	_hero.modulate = Color.WHITE


## Steps run one after another (the default).
func _sequence() -> void:
	_reset_hero()
	var t := create_tween()
	t.tween_property(_hero, "position:x", 1000.0, 0.5).set_trans(Tween.TRANS_QUAD)
	t.tween_property(_hero, "position:y", 350.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_property(_hero, "position", Vector2(760, 200), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)


## set_parallel() (or .parallel() per step) runs steps at the same time.
func _parallel() -> void:
	_reset_hero()
	var t := create_tween().set_parallel()
	t.tween_property(_hero, "rotation", TAU, 0.8)
	t.tween_property(_hero, "scale", Vector2(1.8, 1.8), 0.4).set_trans(Tween.TRANS_BACK)
	t.tween_property(_hero, "modulate", Color(0.4, 1, 0.6), 0.8)
	t.chain().tween_property(_hero, "scale", Vector2.ONE, 0.3)  # chain() = back to sequential


func _loop() -> void:
	_reset_hero()
	var t := create_tween().set_loops(3)
	t.tween_property(_hero, "position:y", 150.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(_hero, "position:y", 200.0, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.finished.connect(func() -> void: AudioManager.play_sfx(AudioManager.beep(880.0, 0.1)))
	t.loop_finished.connect(func(n: int) -> void: _counter.text = "loop %d" % (n + 1))


## tween_method calls a function with the interpolated value - for things that
## aren't properties (a score counter, a shader parameter, a sound).
func _method() -> void:
	create_tween().tween_method(func(v: int) -> void: _counter.text = "Score: %d" % v, 0, 12345, 1.5) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


## Tweens are awaitable: write timed sequences as straight-line code.
func _await_demo() -> void:
	_reset_hero()
	_counter.text = "3..."
	await create_tween().tween_property(_hero, "scale", Vector2(0.6, 0.6), 0.4).finished
	_counter.text = "2..."
	await create_tween().tween_property(_hero, "scale", Vector2(1.4, 1.4), 0.4).finished
	_counter.text = "1..."
	await get_tree().create_timer(0.4).timeout
	_counter.text = "Go!"
	await create_tween().tween_property(_hero, "position:x", 1100.0, 0.3).finished
	_reset_hero()


func _juice(button: Button) -> void:
	button.pivot_offset = button.size / 2.0
	var t := create_tween()
	t.tween_property(button, "scale", Vector2(1.08, 1.08), 0.08)
	t.tween_property(button, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)


## AnimationPlayer: keyframed tracks, normally authored in the Animation panel.
## Built here in code to show the structure: Library -> Animation -> tracks -> keys.
func _build_animation() -> void:
	var anim := Animation.new()
	anim.length = 1.2
	var pos := anim.add_track(Animation.TYPE_VALUE)
	# Track paths are relative to the AnimationPlayer's root_node (its parent by default).
	anim.track_set_path(pos, NodePath("%s:position" % _anim_box.name))
	anim.track_insert_key(pos, 0.0, Vector2(760, 480))
	anim.track_insert_key(pos, 0.4, Vector2(900, 400))
	anim.track_insert_key(pos, 0.8, Vector2(1040, 480))
	anim.track_insert_key(pos, 1.2, Vector2(760, 480))
	anim.track_set_interpolation_type(pos, Animation.INTERPOLATION_CUBIC)
	var col := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(col, NodePath("%s:color" % _anim_box.name))
	anim.track_insert_key(col, 0.0, Color(0.4, 0.8, 1.0))
	anim.track_insert_key(col, 0.6, Color(1.0, 0.4, 0.6))
	anim.track_insert_key(col, 1.2, Color(0.4, 0.8, 1.0))
	# Method track: calls a function at a given time (footsteps, spawn effects...).
	var m := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(m, NodePath("."))  # "." = the root node itself (this demo)
	anim.track_insert_key(m, 0.8, {"method": &"_on_anim_event", "args": ["landed"]})
	var lib := AnimationLibrary.new()
	lib.add_animation(&"bounce", anim)
	_anim_player.add_animation_library(&"demo", lib)


func _on_anim_event(what: String) -> void:
	_counter.text = "Animation event: " + what
