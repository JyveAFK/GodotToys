extends Node3D
## Day/night demo: a little street with lamps that switch on at night via the
## DayNightCycle's signals. Drag the sliders to scrub time or speed it up.

const PLAYER_SCENE := preload("res://demos/player_third_person/player_third_person.tscn")

var _nodCycle := DayNightCycle.new()
var _nodLampArray: Array[OmniLight3D] = []
var _nodClock := Label.new()
var _nodTimeSlider := HSlider.new()


func _ready() -> void:
	var nodEnv := LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(80, 80))
	for intIndex in 6:  # two rows of houses
		for intSide: int in [-1, 1]:
			var fltHeight := randf_range(3, 6)
			LevelBuilder.add_box(self, Vector3(intSide * 9, fltHeight / 2.0, -25 + intIndex * 10), Vector3(6, fltHeight, 7), Color.from_hsv(randf(), 0.25, 0.8))
	for intIndex in 6:  # street lamps
		for intSide: int in [-1, 1]:
			LevelBuilder.add_box(self, Vector3(intSide * 4.5, 1.75, -20 + intIndex * 10), Vector3(0.15, 3.5, 0.15), Color(0.15, 0.15, 0.15))
			var nodLamp := OmniLight3D.new()
			nodLamp.position = Vector3(intSide * 4.5, 3.6, -20 + intIndex * 10)
			nodLamp.light_color = Color(1.0, 0.75, 0.45)
			nodLamp.omni_range = 8.0
			nodLamp.light_energy = 0.0
			add_child(nodLamp)
			_nodLampArray.append(nodLamp)

	_nodCycle.nodSun = get_node("Sun")
	_nodCycle.nodWorldEnvironment = nodEnv
	_nodCycle.fltTimeOfDay = 16.0
	_nodCycle.fltDayLengthSeconds = 90.0
	add_child(_nodCycle)
	_nodCycle.night_started.connect(_set_lamps.bind(true))
	_nodCycle.day_started.connect(_set_lamps.bind(false))
	_set_lamps(not _nodCycle.bolIsDay)

	var nodPlayer := PLAYER_SCENE.instantiate() as Node3D
	add_child(nodPlayer)
	nodPlayer.position = Vector3(0, 0.1, 20)

	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodBox := VBoxContainer.new()
	nodBox.position = Vector2(12, 80)
	nodBox.custom_minimum_size.x = 300
	nodUi.add_child(nodBox)
	_nodClock.add_theme_font_size_override("font_size", 28)
	nodBox.add_child(_nodClock)
	nodBox.add_child(_label("Time of day"))
	_nodTimeSlider.max_value = 24.0
	_nodTimeSlider.step = 0.01
	_nodTimeSlider.value_changed.connect(func(fltValue: float) -> void:
		if _nodTimeSlider.has_focus():
			_nodCycle.fltTimeOfDay = fltValue)
	nodBox.add_child(_nodTimeSlider)
	nodBox.add_child(_label("Speed"))
	var nodSpeed := HSlider.new()
	nodSpeed.min_value = 0.0
	nodSpeed.max_value = 20.0
	nodSpeed.value = 1.0
	nodSpeed.value_changed.connect(func(fltValue: float) -> void: _nodCycle.fltTimeScale = fltValue)
	nodBox.add_child(nodSpeed)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("Watch the sun set and the lamps come on. Sliders: scrub time / change speed (release mouse with Esc).")


func _process(_fltDelta: float) -> void:
	_nodClock.text = _nodCycle.get_clock_text() + ("  day" if _nodCycle.bolIsDay else "  night")
	if not _nodTimeSlider.has_focus():
		_nodTimeSlider.set_value_no_signal(_nodCycle.fltTimeOfDay)


func _set_lamps(bolOn: bool) -> void:
	for nodLamp in _nodLampArray:
		create_tween().tween_property(nodLamp, "light_energy", 2.5 if bolOn else 0.0, 1.5)


func _label(strText: String) -> Label:
	var nodLabel := Label.new()
	nodLabel.text = strText
	return nodLabel
