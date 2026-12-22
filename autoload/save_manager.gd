extends Node
## Save slots - autoloaded as `SaveManager`.
##
## Shows the patterns you need for a real save system:
##   * JSON save files in user://saves/slot_N.json (readable, diff-able)
##   * Optional encryption with FileAccess.open_encrypted_with_pass()
##   * Atomic writes: write to .tmp, then rename, so a crash can't corrupt a save
##   * A version number + migrate() for when your save format changes
##   * Metadata (timestamp, play time) for a "load game" list
##   * The "persist" group: any node in it with save_data()/load_data() is saved
##     automatically, keyed by its path in the scene
##   * Converting Vector2/Vector3/Color for JSON (JSON only knows numbers,
##     strings, bools, arrays, objects)
##
## For settings use ConfigFile (see Settings). Avoid loading .tres/.res saves
## from untrusted sources: resources can contain scripts that run on load.

signal save_completed(slot: int, ok: bool)
signal load_completed(slot: int, ok: bool)

const SAVE_DIR := "user://saves/"
const SAVE_VERSION := 2
const PERSIST_GROUP := &"persist"
## Change this per project. Not real security (it ships in your game), but it
## stops casual editing of save files.
const ENCRYPTION_PASS := "change-me-per-project"

var bolEncrypt := false  ## Toggle in the save/load demo.


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func slot_path(intSlot: int) -> String:
	return SAVE_DIR + "slot_%d.%s" % [intSlot, "sav" if bolEncrypt else "json"]


func save_game(intSlot: int) -> Error:
	var dicData := {
		"version": SAVE_VERSION,
		"meta": {
			"timestamp": Time.get_unix_time_from_system(),
			"datetime": Time.get_datetime_string_from_system(false, true),
			"scene": get_tree().current_scene.scene_file_path if get_tree().current_scene else "",
			"play_time": GameState.fltPlayTime,
			"player_name": GameState.strPlayerName,
		},
		"game": GameState.to_dict(),
		"nodes": _collect_persist_nodes(),
	}
	var intErr := _write_atomic(slot_path(intSlot), JSON.stringify(dicData, "\t"))
	save_completed.emit(intSlot, intErr == OK)
	if intErr == OK:
		EventBus.game_saved.emit(intSlot)
	return intErr


func load_game(intSlot: int) -> Error:
	var dicData := read_slot(intSlot)
	if dicData.is_empty():
		load_completed.emit(intSlot, false)
		return ERR_FILE_CANT_READ
	dicData = migrate(dicData)
	GameState.from_dict(dicData.get("game", {}))
	_apply_persist_nodes(dicData.get("nodes", {}))
	load_completed.emit(intSlot, true)
	EventBus.game_loaded.emit(intSlot)
	return OK


## Returns the parsed save dictionary, or {} if missing/corrupt.
func read_slot(intSlot: int) -> Dictionary:
	var strPath := _existing_slot_path(intSlot)
	if strPath == "":
		return {}
	var objFile: FileAccess
	if strPath.ends_with(".sav"):
		objFile = FileAccess.open_encrypted_with_pass(strPath, FileAccess.READ, ENCRYPTION_PASS)
	else:
		objFile = FileAccess.open(strPath, FileAccess.READ)
	if objFile == null:
		push_warning("SaveManager: can't open %s (%s)" % [strPath, error_string(FileAccess.get_open_error())])
		return {}
	var resJson := JSON.new()
	if resJson.parse(objFile.get_as_text()) != OK:
		push_warning("SaveManager: corrupt save %s line %d: %s" % [strPath, resJson.get_error_line(), resJson.get_error_message()])
		return {}
	return resJson.data if resJson.data is Dictionary else {}


func get_raw_text(intSlot: int) -> String:
	var strPath := _existing_slot_path(intSlot)
	if strPath == "" or strPath.ends_with(".sav"):
		return "(encrypted or missing)" if strPath != "" else "(empty slot)"
	return FileAccess.get_file_as_string(strPath)


func delete_slot(intSlot: int) -> void:
	for strExt: String in ["json", "sav"]:
		var strPath := SAVE_DIR + "slot_%d.%s" % [intSlot, strExt]
		if FileAccess.file_exists(strPath):
			DirAccess.remove_absolute(strPath)


func slot_exists(intSlot: int) -> bool:
	return _existing_slot_path(intSlot) != ""


## Metadata for a "Load game" screen, without loading the game.
func get_slot_info(intSlot: int) -> Dictionary:
	var dicData := read_slot(intSlot)
	return dicData.get("meta", {})


## Upgrades old saves step by step. Bump SAVE_VERSION and add a branch whenever
## the format changes, so players never lose progress.
func migrate(dicData: Dictionary) -> Dictionary:
	var intVersion := int(dicData.get("version", 1))
	if intVersion < 2:
		# v1 stored gold at the top level; v2 moved it into "game".
		var dicGame: Dictionary = dicData.get("game", {})
		dicGame["gold"] = dicData.get("gold", 0)
		dicData["game"] = dicGame
		intVersion = 2
	dicData["version"] = intVersion
	return dicData


func _existing_slot_path(intSlot: int) -> String:
	for strExt: String in ["json", "sav"]:
		var strPath := SAVE_DIR + "slot_%d.%s" % [intSlot, strExt]
		if FileAccess.file_exists(strPath):
			return strPath
	return ""


func _write_atomic(strPath: String, strText: String) -> Error:
	var strTmp := strPath + ".tmp"
	var objFile: FileAccess
	if bolEncrypt:
		objFile = FileAccess.open_encrypted_with_pass(strTmp, FileAccess.WRITE, ENCRYPTION_PASS)
	else:
		objFile = FileAccess.open(strTmp, FileAccess.WRITE)
	if objFile == null:
		return FileAccess.get_open_error()
	objFile.store_string(strText)
	objFile.close()  # flush before renaming
	# Remove the other format so a slot only ever has one file.
	var strOther := strPath.get_basename() + (".json" if bolEncrypt else ".sav")
	if FileAccess.file_exists(strOther):
		DirAccess.remove_absolute(strOther)
	return DirAccess.rename_absolute(strTmp, strPath)


# --- "persist" group -------------------------------------------------------


func _collect_persist_nodes() -> Dictionary:
	var dicOut := {}
	var nodScene := get_tree().current_scene
	for nodNode in get_tree().get_nodes_in_group(PERSIST_GROUP):
		if not nodNode.has_method("save_data"):
			push_warning("%s is in 'persist' but has no save_data()" % nodNode.name)
			continue
		var strKey := String(nodScene.get_path_to(nodNode)) if nodScene else String(nodNode.get_path())
		dicOut[strKey] = nodNode.save_data()
	return dicOut


func _apply_persist_nodes(dicNodes: Dictionary) -> void:
	var nodScene := get_tree().current_scene
	if nodScene == null:
		return
	for strKey: String in dicNodes:
		var nodNode := nodScene.get_node_or_null(strKey)
		if nodNode and nodNode.has_method("load_data"):
			nodNode.load_data(dicNodes[strKey])


# --- JSON helpers for engine types ----------------------------------------
# JSON.from_native()/to_native() also exist (4.4+) and handle every type, but
# produce a more verbose format. These small helpers keep files readable.

static func vec2_to_json(vc2Value: Vector2) -> Array:
	return [vc2Value.x, vc2Value.y]


static func json_to_vec2(objObject: Variant) -> Vector2:
	return Vector2(objObject[0], objObject[1]) if objObject is Array and objObject.size() >= 2 else Vector2.ZERO


static func vec3_to_json(vc3Value: Vector3) -> Array:
	return [vc3Value.x, vc3Value.y, vc3Value.z]


static func json_to_vec3(objObject: Variant) -> Vector3:
	return Vector3(objObject[0], objObject[1], objObject[2]) if objObject is Array and objObject.size() >= 3 else Vector3.ZERO


static func color_to_json(colValue: Color) -> String:
	return colValue.to_html()


static func json_to_color(objObject: Variant) -> Color:
	return Color.from_string(str(objObject), Color.WHITE)
