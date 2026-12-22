class_name DialogueRunner
extends RefCounted
## Walks a JSON dialogue tree. Pure logic, no UI - the DialogueBox displays
## whatever this emits. That split lets you test dialogue without a scene and
## reuse the runner for speech bubbles, a phone UI, etc.
##
##   var objRunner := DialogueRunner.new()
##   objRunner.line_shown.connect(...)       # speaker, text, choices
##   objRunner.start("res://demos/dialogue/merchant.json")
##   objRunner.advance()                     # for nodes without choices
##   objRunner.choose(intIndex)              # pick one of the visible choices
##
## Conditions (all strings, so they live happily in JSON):
##   flag:x  !flag:x  gold>=10  gold<5  has_item:gem  !has_item:gem
##   quest_started:id  !quest_started:id  quest_done:id
## Actions:
##   set_flag:x  clear_flag:x  give_gold:5  take_gold:5
##   give_item:apple:2  take_item:gem:1  start_quest:id

signal started(strDialogueId: StringName)
signal line_shown(speaker: String, text: String, choices: Array[String])
signal finished(strDialogueId: StringName)

var strDialogueId: StringName
var bolIsRunning := false
var _dicNodes: Dictionary = {}
var _dicCurrent: Dictionary = {}
var _dicVisibleChoiceArray: Array[Dictionary] = []


func start(strPath: String) -> bool:
	var strText := FileAccess.get_file_as_string(strPath)
	var objData: Variant = JSON.parse_string(strText)
	if not objData is Dictionary:
		push_error("Dialogue: can't parse %s" % strPath)
		return false
	_dicNodes = objData.get("nodes", {})
	strDialogueId = StringName(strPath.get_file().get_basename())
	bolIsRunning = true
	started.emit(strDialogueId)
	EventBus.dialogue_started.emit(strDialogueId)
	_go_to(_resolve_start(objData.get("start", "")))
	return true


func _resolve_start(objStart: Variant) -> String:
	if objStart is String:
		return objStart
	for dicEntry: Dictionary in objStart:
		if check_condition(dicEntry.get("condition", "")):
			return dicEntry["node"]
	return "end"


## Continue from a node that has no choices.
func advance() -> void:
	if not bolIsRunning or not _dicVisibleChoiceArray.is_empty():
		return
	_go_to(_dicCurrent.get("next", "end"))


func choose(intIndex: int) -> void:
	if not bolIsRunning or intIndex < 0 or intIndex >= _dicVisibleChoiceArray.size():
		return
	var dicChoice := _dicVisibleChoiceArray[intIndex]
	run_actions(dicChoice.get("actions", []))
	_go_to(dicChoice.get("next", "end"))


func stop() -> void:
	if bolIsRunning:
		bolIsRunning = false
		finished.emit(strDialogueId)
		EventBus.dialogue_finished.emit(strDialogueId)


func _go_to(strNodeId: String) -> void:
	if strNodeId == "end" or not _dicNodes.has(strNodeId):
		if strNodeId != "end":
			push_warning("Dialogue: missing node '%s'" % strNodeId)
		stop()
		return
	_dicCurrent = _dicNodes[strNodeId]
	run_actions(_dicCurrent.get("actions", []))
	_dicVisibleChoiceArray.clear()
	var strLabelArray: Array[String] = []
	for dicChoice: Dictionary in _dicCurrent.get("choices", []):
		if check_condition(dicChoice.get("condition", "")):
			_dicVisibleChoiceArray.append(dicChoice)
			strLabelArray.append(format_text(dicChoice["text"]))
	line_shown.emit(_dicCurrent.get("speaker", ""), format_text(_dicCurrent.get("text", "")), strLabelArray)


func format_text(strText: String) -> String:
	# String.format replaces {key} with dictionary values.
	return strText.format({"player_name": GameState.strPlayerName, "gold": GameState.intGold})


# --- conditions & actions ----------------------------------------------------

static func check_condition(strCondition: String) -> bool:
	strCondition = strCondition.strip_edges()
	if strCondition == "":
		return true
	if strCondition.begins_with("!"):
		return not check_condition(strCondition.substr(1))
	for strOp: String in [">=", "<=", ">", "<", "=="]:
		if strOp in strCondition:
			var strPartArray := strCondition.split(strOp)
			var fltValue := _get_number(strPartArray[0].strip_edges())
			var fltTarget := float(strPartArray[1])
			match strOp:
				">=": return fltValue >= fltTarget
				"<=": return fltValue <= fltTarget
				">": return fltValue > fltTarget
				"<": return fltValue < fltTarget
				"==": return is_equal_approx(fltValue, fltTarget)
	var strKvArray := strCondition.split(":")
	var strArg := strKvArray[1] if strKvArray.size() > 1 else ""
	match strKvArray[0]:
		"flag": return GameState.has_flag(StringName(strArg))
		"has_item": return GameState.objInventory.has(StringName(strArg))
		"quest_started": return QuestManager.get_status(StringName(strArg)) != QuestManager.Status.INACTIVE
		"quest_done": return QuestManager.get_status(StringName(strArg)) == QuestManager.Status.COMPLETED
	push_warning("Dialogue: unknown condition '%s'" % strCondition)
	return false


static func _get_number(strVariable: String) -> float:
	match strVariable:
		"gold": return GameState.intGold
	push_warning("Dialogue: unknown variable '%s'" % strVariable)
	return 0.0


static func run_actions(objActionArray: Array) -> void:
	for strAction: String in objActionArray:
		var strPartArray := strAction.split(":")
		match strPartArray[0]:
			"set_flag": GameState.set_flag(StringName(strPartArray[1]), true)
			"clear_flag": GameState.set_flag(StringName(strPartArray[1]), false)
			"give_gold": GameState.intGold += int(strPartArray[1])
			"take_gold": GameState.intGold -= int(strPartArray[1])
			"give_item":
				var resItem := ItemDatabase.get_item(StringName(strPartArray[1]))
				if resItem:
					GameState.objInventory.add_item(resItem, int(strPartArray[2]) if strPartArray.size() > 2 else 1)
			"take_item": GameState.objInventory.remove_item(StringName(strPartArray[1]), int(strPartArray[2]) if strPartArray.size() > 2 else 1)
			"start_quest": QuestManager.start_quest(StringName(strPartArray[1]))
			_: push_warning("Dialogue: unknown action '%s'" % strAction)
