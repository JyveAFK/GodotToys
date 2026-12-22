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

var encrypt := false  ## Toggle in the save/load demo.


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func slot_path(slot: int) -> String:
	return SAVE_DIR + "slot_%d.%s" % [slot, "sav" if encrypt else "json"]


func save_game(slot: int) -> Error:
	var data := {
		"version": SAVE_VERSION,
		"meta": {
			"timestamp": Time.get_unix_time_from_system(),
			"datetime": Time.get_datetime_string_from_system(false, true),
			"scene": get_tree().current_scene.scene_file_path if get_tree().current_scene else "",
			"play_time": GameState.play_time,
			"player_name": GameState.player_name,
		},
		"game": GameState.to_dict(),
		"nodes": _collect_persist_nodes(),
	}
	var err := _write_atomic(slot_path(slot), JSON.stringify(data, "\t"))
	save_completed.emit(slot, err == OK)
	if err == OK:
		EventBus.game_saved.emit(slot)
	return err


func load_game(slot: int) -> Error:
	var data := read_slot(slot)
	if data.is_empty():
		load_completed.emit(slot, false)
		return ERR_FILE_CANT_READ
	data = migrate(data)
	GameState.from_dict(data.get("game", {}))
	_apply_persist_nodes(data.get("nodes", {}))
	load_completed.emit(slot, true)
	EventBus.game_loaded.emit(slot)
	return OK


## Returns the parsed save dictionary, or {} if missing/corrupt.
func read_slot(slot: int) -> Dictionary:
	var path := _existing_slot_path(slot)
	if path == "":
		return {}
	var file: FileAccess
	if path.ends_with(".sav"):
		file = FileAccess.open_encrypted_with_pass(path, FileAccess.READ, ENCRYPTION_PASS)
	else:
		file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("SaveManager: can't open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_warning("SaveManager: corrupt save %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data if json.data is Dictionary else {}


func get_raw_text(slot: int) -> String:
	var path := _existing_slot_path(slot)
	if path == "" or path.ends_with(".sav"):
		return "(encrypted or missing)" if path != "" else "(empty slot)"
	return FileAccess.get_file_as_string(path)


func delete_slot(slot: int) -> void:
	for ext in ["json", "sav"]:
		var p := SAVE_DIR + "slot_%d.%s" % [slot, ext]
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func slot_exists(slot: int) -> bool:
	return _existing_slot_path(slot) != ""


## Metadata for a "Load game" screen, without loading the game.
func get_slot_info(slot: int) -> Dictionary:
	var data := read_slot(slot)
	return data.get("meta", {})


## Upgrades old saves step by step. Bump SAVE_VERSION and add a branch whenever
## the format changes, so players never lose progress.
func migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 1))
	if v < 2:
		# v1 stored gold at the top level; v2 moved it into "game".
		var game: Dictionary = data.get("game", {})
		game["gold"] = data.get("gold", 0)
		data["game"] = game
		v = 2
	data["version"] = v
	return data


func _existing_slot_path(slot: int) -> String:
	for ext in ["json", "sav"]:
		var p := SAVE_DIR + "slot_%d.%s" % [slot, ext]
		if FileAccess.file_exists(p):
			return p
	return ""


func _write_atomic(path: String, text: String) -> Error:
	var tmp := path + ".tmp"
	var file: FileAccess
	if encrypt:
		file = FileAccess.open_encrypted_with_pass(tmp, FileAccess.WRITE, ENCRYPTION_PASS)
	else:
		file = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()  # flush before renaming
	# Remove the other format so a slot only ever has one file.
	var other := path.get_basename() + (".json" if encrypt else ".sav")
	if FileAccess.file_exists(other):
		DirAccess.remove_absolute(other)
	return DirAccess.rename_absolute(tmp, path)


# --- "persist" group -------------------------------------------------------


func _collect_persist_nodes() -> Dictionary:
	var out := {}
	var scene := get_tree().current_scene
	for node in get_tree().get_nodes_in_group(PERSIST_GROUP):
		if not node.has_method("save_data"):
			push_warning("%s is in 'persist' but has no save_data()" % node.name)
			continue
		var key := String(scene.get_path_to(node)) if scene else String(node.get_path())
		out[key] = node.save_data()
	return out


func _apply_persist_nodes(nodes: Dictionary) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for key: String in nodes:
		var node := scene.get_node_or_null(key)
		if node and node.has_method("load_data"):
			node.load_data(nodes[key])


# --- JSON helpers for engine types ----------------------------------------
# JSON.from_native()/to_native() also exist (4.4+) and handle every type, but
# produce a more verbose format. These small helpers keep files readable.

static func vec2_to_json(v: Vector2) -> Array:
	return [v.x, v.y]


static func json_to_vec2(a: Variant) -> Vector2:
	return Vector2(a[0], a[1]) if a is Array and a.size() >= 2 else Vector2.ZERO


static func vec3_to_json(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func json_to_vec3(a: Variant) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array and a.size() >= 3 else Vector3.ZERO


static func color_to_json(c: Color) -> String:
	return c.to_html()


static func json_to_color(s: Variant) -> Color:
	return Color.from_string(str(s), Color.WHITE)
