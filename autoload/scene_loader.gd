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

var bolIsLoading := false

var _nodFade := ColorRect.new()
var _nodPanel := VBoxContainer.new()
var _nodLabel := Label.new()
var _nodBar := ProgressBar.new()
var _strLoadingPath := ""


func _ready() -> void:
	layer = 100  # above every other CanvasLayer
	process_mode = Node.PROCESS_MODE_ALWAYS
	_nodFade.color = Color.BLACK
	_nodFade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nodFade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nodFade.modulate.a = 0.0
	add_child(_nodFade)

	_nodPanel.set_anchors_preset(Control.PRESET_CENTER)
	_nodPanel.custom_minimum_size = Vector2(400, 0)
	_nodPanel.position = Vector2(-200, -30)
	_nodPanel.visible = false
	_nodLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nodBar.max_value = 1.0
	_nodBar.step = 0.001
	_nodPanel.add_child(_nodLabel)
	_nodPanel.add_child(_nodBar)
	_nodFade.add_child(_nodPanel)
	set_process(false)


func change_scene(strPath: String) -> void:
	if bolIsLoading:
		return
	if not ResourceLoader.exists(strPath):
		push_error("SceneLoader: no scene at %s" % strPath)
		return
	bolIsLoading = true
	scene_changing.emit(strPath)
	_nodFade.mouse_filter = Control.MOUSE_FILTER_STOP  # block clicks during transition
	await _tween_fade(1.0)
	get_tree().paused = false  # in case we left from a pause menu
	_nodLabel.text = "Loading %s" % strPath.get_file().get_basename().capitalize()
	_nodBar.value = 0.0
	_nodPanel.visible = true
	var intErr := ResourceLoader.load_threaded_request(strPath, "PackedScene", true)
	if intErr != OK:
		push_error("SceneLoader: load request failed (%s)" % error_string(intErr))
		await _finish()
		return
	_strLoadingPath = strPath
	set_process(true)


func _process(_fltDelta: float) -> void:
	var objProgressArray := []
	var intStatus := ResourceLoader.load_threaded_get_status(_strLoadingPath, objProgressArray)
	match intStatus:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_nodBar.value = objProgressArray[0]
			load_progress.emit(_strLoadingPath, objProgressArray[0])
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			_nodBar.value = 1.0
			var resPacked := ResourceLoader.load_threaded_get(_strLoadingPath) as PackedScene
			get_tree().change_scene_to_packed(resPacked)
			var strPath := _strLoadingPath
			# Wait for the new scene to enter the tree before fading in.
			await get_tree().scene_changed
			scene_changed.emit(strPath)
			await _finish()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			set_process(false)
			push_error("SceneLoader: failed to load %s" % _strLoadingPath)
			await _finish()


func _finish() -> void:
	_nodPanel.visible = false
	await _tween_fade(0.0)
	_nodFade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bolIsLoading = false


func _tween_fade(fltAlpha: float) -> void:
	var objTween := create_tween()
	objTween.tween_property(_nodFade, "modulate:a", fltAlpha, FADE_TIME)
	await objTween.finished
