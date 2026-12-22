extends Node
## Loads every demo in DemoRegistry, runs it for a moment, then moves on.
## Watch the console for SCRIPT ERROR lines between the progress messages.
##     godot res://tests/smoke_test.tscn            (with a window)
##     godot --headless res://tests/smoke_test.tscn (no window; shaders not compiled)

@export var seconds_per_demo := 1.5


func _ready() -> void:
	await get_tree().process_frame  # can't add scenes while root is still setting up
	var demos := DemoRegistry.DEMOS
	var start := Time.get_ticks_msec()
	for i in demos.size():
		var d: Dictionary = demos[i]
		print("[smoke] (%d/%d) %3d%%  %s  (%s)" % [i + 1, demos.size(), roundi(100.0 * i / demos.size()), d.name, d.path])
		var scene := load(d.path) as PackedScene
		if scene == null:
			printerr("[smoke]   FAILED to load %s" % d.path)
			continue
		var inst := scene.instantiate()
		get_tree().root.add_child(inst)
		get_tree().current_scene = inst
		await get_tree().create_timer(seconds_per_demo).timeout
		get_tree().paused = false
		inst.queue_free()
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("[smoke] 100%%  finished %d demos in %.1fs" % [demos.size(), (Time.get_ticks_msec() - start) / 1000.0])
	get_tree().quit()
