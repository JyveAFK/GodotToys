extends CanvasLayer
## Help text + debug overlay shown on top of every demo - autoloaded as `DemoOverlay`.
##
##   DemoOverlay.set_help("WASD move, Space jump")   (call from a demo's _ready)
##   F1 = back to the main menu, F3 = toggle the performance overlay
##
## The debug panel reads engine counters from the Performance singleton - the
## same numbers as the editor's Debugger > Monitors tab.

const MENU_SCENE := "res://ui/main_menu.tscn"

var _nodHelp := Label.new()
var _nodDebug := Label.new()
var _bolDebugVisible := false
var _fltUpdateTimer := 0.0


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_nodHelp.position = Vector2(12, 8)
	_nodHelp.add_theme_color_override("font_outline_color", Color.BLACK)
	_nodHelp.add_theme_constant_override("outline_size", 4)
	add_child(_nodHelp)
	_nodDebug.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_nodDebug.position = Vector2(-300, 8)
	_nodDebug.custom_minimum_size = Vector2(290, 0)
	_nodDebug.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_nodDebug.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	_nodDebug.add_theme_color_override("font_outline_color", Color.BLACK)
	_nodDebug.add_theme_constant_override("outline_size", 4)
	_nodDebug.visible = false
	add_child(_nodDebug)
	# Every new scene starts with no help text until it sets its own.
	SceneLoader.scene_changing.connect(func(_strPath: String) -> void: set_help(""))


func set_help(strText: String) -> void:
	var strFooter := "F1: menu   F3: debug"
	_nodHelp.text = strFooter if strText == "" else strText + "\n" + strFooter
	_nodHelp.visible = not _is_menu()


func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent.is_action_pressed(&"back_to_menu") and not _is_menu():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		SceneLoader.change_scene(MENU_SCENE)
		get_viewport().set_input_as_handled()
	elif resEvent.is_action_pressed(&"toggle_debug"):
		_bolDebugVisible = not _bolDebugVisible
		_nodDebug.visible = _bolDebugVisible


func _process(fltDelta: float) -> void:
	if not _bolDebugVisible:
		return
	_fltUpdateTimer -= fltDelta
	if _fltUpdateTimer > 0.0:
		return
	_fltUpdateTimer = 0.25  # updating text every frame is wasteful
	_nodDebug.text = "\n".join([
		"FPS: %d" % Engine.get_frames_per_second(),
		"Process: %.2f ms" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0),
		"Physics: %.2f ms" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0),
		"Draw calls: %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"Objects: %d" % Performance.get_monitor(Performance.OBJECT_COUNT),
		"Nodes: %d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"Static mem: %.1f MB" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		"Video mem: %.1f MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
	])


func _is_menu() -> bool:
	var nodScene := get_tree().current_scene
	return nodScene == null or nodScene.scene_file_path == MENU_SCENE
