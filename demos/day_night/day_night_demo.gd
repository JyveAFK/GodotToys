extends Node3D
## Day/night demo: a little street with lamps that switch on at night via the
## DayNightCycle's signals. Drag the sliders to scrub time or speed it up.

const PLAYER_SCENE := preload("res://demos/player_third_person/player_third_person.tscn")

var _cycle := DayNightCycle.new()
var _lamps: Array[OmniLight3D] = []
var _clock := Label.new()
var _time_slider := HSlider.new()


func _ready() -> void:
	var env := LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(80, 80))
	for i in 6:  # two rows of houses
		for side in [-1, 1]:
			var h := randf_range(3, 6)
			LevelBuilder.add_box(self, Vector3(side * 9, h / 2.0, -25 + i * 10), Vector3(6, h, 7), Color.from_hsv(randf(), 0.25, 0.8))
	for i in 6:  # street lamps
		for side in [-1, 1]:
			LevelBuilder.add_box(self, Vector3(side * 4.5, 1.75, -20 + i * 10), Vector3(0.15, 3.5, 0.15), Color(0.15, 0.15, 0.15))
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(side * 4.5, 3.6, -20 + i * 10)
			lamp.light_color = Color(1.0, 0.75, 0.45)
			lamp.omni_range = 8.0
			lamp.light_energy = 0.0
			add_child(lamp)
			_lamps.append(lamp)

	_cycle.sun = get_node("Sun")
	_cycle.world_environment = env
	_cycle.time_of_day = 16.0
	_cycle.day_length_seconds = 90.0
	add_child(_cycle)
	_cycle.night_started.connect(_set_lamps.bind(true))
	_cycle.day_started.connect(_set_lamps.bind(false))
	_set_lamps(not _cycle.is_day)

	var player := PLAYER_SCENE.instantiate() as Node3D
	add_child(player)
	player.position = Vector3(0, 0.1, 20)

	var ui := CanvasLayer.new()
	add_child(ui)
	var box := VBoxContainer.new()
	box.position = Vector2(12, 80)
	box.custom_minimum_size.x = 300
	ui.add_child(box)
	_clock.add_theme_font_size_override("font_size", 28)
	box.add_child(_clock)
	box.add_child(_label("Time of day"))
	_time_slider.max_value = 24.0
	_time_slider.step = 0.01
	_time_slider.value_changed.connect(func(v: float) -> void:
		if _time_slider.has_focus():
			_cycle.time_of_day = v)
	box.add_child(_time_slider)
	box.add_child(_label("Speed"))
	var speed := HSlider.new()
	speed.min_value = 0.0
	speed.max_value = 20.0
	speed.value = 1.0
	speed.value_changed.connect(func(v: float) -> void: _cycle.time_scale = v)
	box.add_child(speed)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("Watch the sun set and the lamps come on. Sliders: scrub time / change speed (release mouse with Esc).")


func _process(_delta: float) -> void:
	_clock.text = _cycle.get_clock_text() + ("  day" if _cycle.is_day else "  night")
	if not _time_slider.has_focus():
		_time_slider.set_value_no_signal(_cycle.time_of_day)


func _set_lamps(on: bool) -> void:
	for lamp in _lamps:
		create_tween().tween_property(lamp, "light_energy", 2.5 if on else 0.0, 1.5)


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l
