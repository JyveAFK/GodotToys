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

var _dicBars := {}  # path -> ProgressBar
var _strPendingArray: Array[String] = []
var _nodSpinner := ColorRect.new()
var _nodStatus := Label.new()
var _intStartMs := 0


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.1, 0.11, 0.14)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)
	var nodVBoxContainer := VBoxContainer.new()
	nodVBoxContainer.position = Vector2(40, 90)
	nodVBoxContainer.custom_minimum_size.x = 600
	nodVBoxContainer.add_theme_constant_override("separation", 10)
	add_child(nodVBoxContainer)
	var nodSceneButton := Button.new()
	nodSceneButton.text = "1. Change scene to the big level (SceneLoader)"
	nodSceneButton.pressed.connect(func() -> void: SceneLoader.change_scene(BIG_LEVEL))
	nodVBoxContainer.add_child(nodSceneButton)
	var nodManualButton := Button.new()
	nodManualButton.text = "2. Load 4 resources manually with progress"
	nodManualButton.pressed.connect(_start_manual)
	nodVBoxContainer.add_child(nodManualButton)
	for strPath: String in MANUAL_LIST:
		var nodLabel := Label.new()
		nodLabel.text = strPath.get_file()
		nodVBoxContainer.add_child(nodLabel)
		var nodBar := ProgressBar.new()
		nodBar.max_value = 1.0
		nodBar.step = 0.001
		nodVBoxContainer.add_child(nodBar)
		_dicBars[strPath] = nodBar
	nodVBoxContainer.add_child(_nodStatus)
	_nodSpinner.size = Vector2(40, 40)
	_nodSpinner.pivot_offset = Vector2(20, 20)
	_nodSpinner.position = Vector2(700, 100)
	_nodSpinner.color = Color(0.4, 0.7, 1.0)
	add_child(_nodSpinner)
	DemoOverlay.set_help("The blue square spins on the main thread: if it stutters, something blocked loading.")


func _start_manual() -> void:
	_strPendingArray.clear()
	_intStartMs = Time.get_ticks_msec()
	for strPath: String in MANUAL_LIST:
		# Already in the cache from a previous load? Then it's instant.
		var intErr := ResourceLoader.load_threaded_request(strPath)
		if intErr == OK:
			_strPendingArray.append(strPath)
			(_dicBars[strPath] as ProgressBar).value = 0.0
	_nodStatus.text = "Loading %d resources..." % _strPendingArray.size()


func _process(fltDelta: float) -> void:
	_nodSpinner.rotation += fltDelta * 4.0
	if _strPendingArray.is_empty():
		return
	for strPath in _strPendingArray.duplicate():
		var objProgressArray := []
		var intStatus := ResourceLoader.load_threaded_get_status(strPath, objProgressArray)
		var nodBar := _dicBars[strPath] as ProgressBar
		match intStatus:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				nodBar.value = objProgressArray[0]
			ResourceLoader.THREAD_LOAD_LOADED:
				nodBar.value = 1.0
				var resRes := ResourceLoader.load_threaded_get(strPath)
				print("[async] loaded %s -> %s" % [strPath.get_file(), resRes])
				_strPendingArray.erase(strPath)
			_:
				push_error("[async] failed: %s" % strPath)
				_strPendingArray.erase(strPath)
	if _strPendingArray.is_empty():
		_nodStatus.text = "All loaded in %d ms. (Loaded resources stay cached; the second run is instant.)" % (Time.get_ticks_msec() - _intStartMs)
