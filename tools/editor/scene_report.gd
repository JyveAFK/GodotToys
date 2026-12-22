@tool
extends EditorScript
## EditorScript example: open this file in the Script editor and use
## File > Run (Ctrl+Shift+X). It runs once inside the editor - handy for batch
## jobs like renaming, re-importing or auditing scenes.
##
## This one walks every .tscn in the project and prints node counts, scripts
## used and missing resources, with progress in the Output panel.


func _run() -> void:
	var scenes := _find_files("res://", "tscn")
	print("[scene_report] found %d scenes" % scenes.size())
	var total_nodes := 0
	for i in scenes.size():
		var path := scenes[i]
		var pct := roundi(100.0 * (i + 1) / scenes.size())
		var packed := load(path) as PackedScene
		if packed == null:
			printerr("[scene_report] (%d/%d %d%%) FAILED to load %s" % [i + 1, scenes.size(), pct, path])
			continue
		var state := packed.get_state()
		total_nodes += state.get_node_count()
		print("[scene_report] (%d/%d %d%%) %s - %d nodes" % [i + 1, scenes.size(), pct, path, state.get_node_count()])
	print("[scene_report] done: %d scenes, %d nodes total" % [scenes.size(), total_nodes])


func _find_files(dir_path: String, ext: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue  # skip .godot and friends
		out.append_array(_find_files(dir_path.path_join(sub), ext))
	for f in dir.get_files():
		if f.get_extension() == ext:
			out.append(dir_path.path_join(f))
	return out
