extends Node
## Loads every demo in DemoRegistry, runs it for a moment, then moves on.
## Watch the console for SCRIPT ERROR lines between the progress messages.
##     godot res://tests/smoke_test.tscn            (with a window)
##     godot --headless res://tests/smoke_test.tscn (no window; shaders not compiled)

@export var fltSecondsPerDemo := 1.5


func _ready() -> void:
	await get_tree().process_frame  # can't add scenes while root is still setting up
	var dicDemoArray := DemoRegistry.DEMOS
	var intStart := Time.get_ticks_msec()
	for intIndex in dicDemoArray.size():
		var dicDemo: Dictionary = dicDemoArray[intIndex]
		print("[smoke] (%d/%d) %3d%%  %s  (%s)" % [intIndex + 1, dicDemoArray.size(), roundi(100.0 * intIndex / dicDemoArray.size()), dicDemo.name, dicDemo.path])
		var resScene := load(dicDemo.path) as PackedScene
		if resScene == null:
			printerr("[smoke]   FAILED to load %s" % dicDemo.path)
			continue
		var nodInst := resScene.instantiate()
		get_tree().root.add_child(nodInst)
		get_tree().current_scene = nodInst
		await get_tree().create_timer(fltSecondsPerDemo).timeout
		get_tree().paused = false
		nodInst.queue_free()
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("[smoke] 100%%  finished %d demos in %.1fs" % [dicDemoArray.size(), (Time.get_ticks_msec() - intStart) / 1000.0])
	get_tree().quit()
