extends CanvasLayer
## Scene transitions with a fade and background (threaded) loading - autoloaded
## as `SceneLoader`.
##
##   SceneLoader.change_scene("res://demos/vehicle/vehicle_demo.tscn")
##
## Flow: fade to black -> ResourceLoader.load_threaded_request() -> poll
## load_threaded_get_status() each frame and show progress -> swap scene with
## change_scene_to_packed() -> fade back in.
##
## Because the load happens on another thread the game keeps rendering, so the
## progress bar and spinner stay smooth even for big scenes.

signal scene_changing(path: String)
signal load_progress(path: String, progress: float)  ## 0..1
signal scene_changed(path: String)

const FADE_TIME := 0.25

var is_loading := false

var _fade := ColorRect.new()
var _panel := VBoxContainer.new()
var _label := Label.new()
var _bar := ProgressBar.new()
var _loading_path := ""


func _ready() -> void:
	layer = 100  # above every other CanvasLayer
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	add_child(_fade)

	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(400, 0)
	_panel.position = Vector2(-200, -30)
	_panel.visible = false
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar.max_value = 1.0
	_bar.step = 0.001
	_panel.add_child(_label)
	_panel.add_child(_bar)
	_fade.add_child(_panel)
	set_process(false)


func change_scene(path: String) -> void:
	if is_loading:
		return
	if not ResourceLoader.exists(path):
		push_error("SceneLoader: no scene at %s" % path)
		return
	is_loading = true
	scene_changing.emit(path)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP  # block clicks during transition
	await _tween_fade(1.0)
	get_tree().paused = false  # in case we left from a pause menu
	_label.text = "Loading %s" % path.get_file().get_basename().capitalize()
	_bar.value = 0.0
	_panel.visible = true
	var err := ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if err != OK:
		push_error("SceneLoader: load request failed (%s)" % error_string(err))
		await _finish()
		return
	_loading_path = path
	set_process(true)


func _process(_delta: float) -> void:
	var progress := []
	var status := ResourceLoader.load_threaded_get_status(_loading_path, progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_bar.value = progress[0]
			load_progress.emit(_loading_path, progress[0])
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			_bar.value = 1.0
			var packed := ResourceLoader.load_threaded_get(_loading_path) as PackedScene
			get_tree().change_scene_to_packed(packed)
			var path := _loading_path
			# Wait for the new scene to enter the tree before fading in.
			await get_tree().scene_changed
			scene_changed.emit(path)
			await _finish()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			set_process(false)
			push_error("SceneLoader: failed to load %s" % _loading_path)
			await _finish()


func _finish() -> void:
	_panel.visible = false
	await _tween_fade(0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	is_loading = false


func _tween_fade(alpha: float) -> void:
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", alpha, FADE_TIME)
	await t.finished
