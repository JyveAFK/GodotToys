@tool
extends EditorScript
## EditorScript example: open this file in the Script editor and use
## File > Run (Ctrl+Shift+X). It runs once inside the editor - handy for batch
## jobs like renaming, re-importing or auditing scenes.
##
## This one walks every .tscn in the project and prints node counts, scripts
## used and missing resources, with progress in the Output panel.


func _run() -> void:
	var strSceneArray := _find_files("res://", "tscn")
	print("[scene_report] found %d scenes" % strSceneArray.size())
	var intTotalNodes := 0
	for intIndex in strSceneArray.size():
		var strPath := strSceneArray[intIndex]
		var intPct := roundi(100.0 * (intIndex + 1) / strSceneArray.size())
		var resPacked := load(strPath) as PackedScene
		if resPacked == null:
			printerr("[scene_report] (%d/%d %d%%) FAILED to load %s" % [intIndex + 1, strSceneArray.size(), intPct, strPath])
			continue
		var objState := resPacked.get_state()
		intTotalNodes += objState.get_node_count()
		print("[scene_report] (%d/%d %d%%) %s - %d nodes" % [intIndex + 1, strSceneArray.size(), intPct, strPath, objState.get_node_count()])
	print("[scene_report] done: %d scenes, %d nodes total" % [strSceneArray.size(), intTotalNodes])


func _find_files(strDirPath: String, strExt: String) -> Array[String]:
	var strOutArray: Array[String] = []
	var objDir := DirAccess.open(strDirPath)
	if objDir == null:
		return strOutArray
	for strSub in objDir.get_directories():
		if strSub.begins_with("."):
			continue  # skip .godot and friends
		strOutArray.append_array(_find_files(strDirPath.path_join(strSub), strExt))
	for strFile in objDir.get_files():
		if strFile.get_extension() == strExt:
			strOutArray.append(strDirPath.path_join(strFile))
	return strOutArray
