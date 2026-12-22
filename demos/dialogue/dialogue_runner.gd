class_name DialogueRunner
extends RefCounted
## Walks a JSON dialogue tree. Pure logic, no UI - the DialogueBox displays
## whatever this emits. That split lets you test dialogue without a scene and
## reuse the runner for speech bubbles, a phone UI, etc.
##
##   var runner := DialogueRunner.new()
##   runner.line_shown.connect(...)       # speaker, text, choices
##   runner.start("res://demos/dialogue/merchant.json")
##   runner.advance()                     # for nodes without choices
##   runner.choose(i)                     # pick one of the visible choices
##
## Conditions (all strings, so they live happily in JSON):
##   flag:x  !flag:x  gold>=10  gold<5  has_item:gem  !has_item:gem
##   quest_started:id  !quest_started:id  quest_done:id
## Actions:
##   set_flag:x  clear_flag:x  give_gold:5  take_gold:5
##   give_item:apple:2  take_item:gem:1  start_quest:id

signal started(dialogue_id: StringName)
signal line_shown(speaker: String, text: String, choices: Array[String])
signal finished(dialogue_id: StringName)

var dialogue_id: StringName
var is_running := false
var _nodes: Dictionary = {}
var _current: Dictionary = {}
var _visible_choices: Array[Dictionary] = []


func start(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("Dialogue: can't parse %s" % path)
		return false
	_nodes = data.get("nodes", {})
	dialogue_id = StringName(path.get_file().get_basename())
	is_running = true
	started.emit(dialogue_id)
	EventBus.dialogue_started.emit(dialogue_id)
	_go_to(_resolve_start(data.get("start", "")))
	return true


func _resolve_start(start: Variant) -> String:
	if start is String:
		return start
	for entry: Dictionary in start:
		if check_condition(entry.get("condition", "")):
			return entry["node"]
	return "end"


## Continue from a node that has no choices.
func advance() -> void:
	if not is_running or not _visible_choices.is_empty():
		return
	_go_to(_current.get("next", "end"))


func choose(index: int) -> void:
	if not is_running or index < 0 or index >= _visible_choices.size():
		return
	var choice := _visible_choices[index]
	run_actions(choice.get("actions", []))
	_go_to(choice.get("next", "end"))


func stop() -> void:
	if is_running:
		is_running = false
		finished.emit(dialogue_id)
		EventBus.dialogue_finished.emit(dialogue_id)


func _go_to(node_id: String) -> void:
	if node_id == "end" or not _nodes.has(node_id):
		if node_id != "end":
			push_warning("Dialogue: missing node '%s'" % node_id)
		stop()
		return
	_current = _nodes[node_id]
	run_actions(_current.get("actions", []))
	_visible_choices.clear()
	var labels: Array[String] = []
	for c: Dictionary in _current.get("choices", []):
		if check_condition(c.get("condition", "")):
			_visible_choices.append(c)
			labels.append(format_text(c["text"]))
	line_shown.emit(_current.get("speaker", ""), format_text(_current.get("text", "")), labels)


func format_text(text: String) -> String:
	# String.format replaces {key} with dictionary values.
	return text.format({"player_name": GameState.player_name, "gold": GameState.gold})


# --- conditions & actions ----------------------------------------------------

static func check_condition(condition: String) -> bool:
	condition = condition.strip_edges()
	if condition == "":
		return true
	if condition.begins_with("!"):
		return not check_condition(condition.substr(1))
	for op in [">=", "<=", ">", "<", "=="]:
		if op in condition:
			var parts := condition.split(op)
			var value := _get_number(parts[0].strip_edges())
			var target := float(parts[1])
			match op:
				">=": return value >= target
				"<=": return value <= target
				">": return value > target
				"<": return value < target
				"==": return is_equal_approx(value, target)
	var kv := condition.split(":")
	var arg := kv[1] if kv.size() > 1 else ""
	match kv[0]:
		"flag": return GameState.has_flag(StringName(arg))
		"has_item": return GameState.inventory.has(StringName(arg))
		"quest_started": return QuestManager.get_status(StringName(arg)) != QuestManager.Status.INACTIVE
		"quest_done": return QuestManager.get_status(StringName(arg)) == QuestManager.Status.COMPLETED
	push_warning("Dialogue: unknown condition '%s'" % condition)
	return false


static func _get_number(variable: String) -> float:
	match variable:
		"gold": return GameState.gold
	push_warning("Dialogue: unknown variable '%s'" % variable)
	return 0.0


static func run_actions(actions: Array) -> void:
	for action: String in actions:
		var p := action.split(":")
		match p[0]:
			"set_flag": GameState.set_flag(StringName(p[1]), true)
			"clear_flag": GameState.set_flag(StringName(p[1]), false)
			"give_gold": GameState.gold += int(p[1])
			"take_gold": GameState.gold -= int(p[1])
			"give_item":
				var item := ItemDatabase.get_item(StringName(p[1]))
				if item:
					GameState.inventory.add_item(item, int(p[2]) if p.size() > 2 else 1)
			"take_item": GameState.inventory.remove_item(StringName(p[1]), int(p[2]) if p.size() > 2 else 1)
			"start_quest": QuestManager.start_quest(StringName(p[1]))
			_: push_warning("Dialogue: unknown action '%s'" % action)
