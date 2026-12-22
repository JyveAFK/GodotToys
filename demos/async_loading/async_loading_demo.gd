extends Control
## Background loading, two ways.
##
## 1. SceneLoader.change_scene(path) - the autoload does fade + threaded load +
##    progress bar + scene swap. What you'd use for level transitions.
##
## 2. Doing it by hand, to load several resources while the UI stays live:
##      ResourceLoader.load_threaded_request(path)
##      each frame: ResourceLoader.load_threaded_get_status(path, progress_array)
##      when LOADED: ResourceLoader.load_threaded_get(path)
##    The spinner keeps turning the whole time because nothing blocks the main thread.

const BIG_LEVEL := "res://demos/async_loading/big_level.tscn"
const MANUAL_LIST := [
	"res://demos/async_loading/big_level.tscn",
	"res://demos/vehicle/car.tscn",
	"res://demos/enemy_ai/enemy_3d.tscn",
	"res://demos/player_third_person/player_third_person.tscn",
]

var _bars := {}  # path -> ProgressBar
var _pending: Array[String] = []
var _spinner := ColorRect.new()
var _status := Label.new()
var _start_ms := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.11, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := VBoxContainer.new()
	v.position = Vector2(40, 90)
	v.custom_minimum_size.x = 600
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var b1 := Button.new()
	b1.text = "1. Change scene to the big level (SceneLoader)"
	b1.pressed.connect(func() -> void: SceneLoader.change_scene(BIG_LEVEL))
	v.add_child(b1)
	var b2 := Button.new()
	b2.text = "2. Load 4 resources manually with progress"
	b2.pressed.connect(_start_manual)
	v.add_child(b2)
	for path: String in MANUAL_LIST:
		var l := Label.new()
		l.text = path.get_file()
		v.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.001
		v.add_child(bar)
		_bars[path] = bar
	v.add_child(_status)
	_spinner.size = Vector2(40, 40)
	_spinner.pivot_offset = Vector2(20, 20)
	_spinner.position = Vector2(700, 100)
	_spinner.color = Color(0.4, 0.7, 1.0)
	add_child(_spinner)
	DemoOverlay.set_help("The blue square spins on the main thread: if it stutters, something blocked loading.")


func _start_manual() -> void:
	_pending.clear()
	_start_ms = Time.get_ticks_msec()
	for path: String in MANUAL_LIST:
		# Already in the cache from a previous load? Then it's instant.
		var err := ResourceLoader.load_threaded_request(path)
		if err == OK:
			_pending.append(path)
			(_bars[path] as ProgressBar).value = 0.0
	_status.text = "Loading %d resources..." % _pending.size()


func _process(delta: float) -> void:
	_spinner.rotation += delta * 4.0
	if _pending.is_empty():
		return
	for path in _pending.duplicate():
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		var bar := _bars[path] as ProgressBar
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				bar.value = progress[0]
			ResourceLoader.THREAD_LOAD_LOADED:
				bar.value = 1.0
				var res := ResourceLoader.load_threaded_get(path)
				print("[async] loaded %s -> %s" % [path.get_file(), res])
				_pending.erase(path)
			_:
				push_error("[async] failed: %s" % path)
				_pending.erase(path)
	if _pending.is_empty():
		_status.text = "All loaded in %d ms. (Loaded resources stay cached; the second run is instant.)" % (Time.get_ticks_msec() - _start_ms)
