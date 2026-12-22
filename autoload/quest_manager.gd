extends Node
## Quest tracking driven by EventBus signals - autoloaded as `QuestManager`.
##
## Quests are defined as data (QUESTS below - could equally be JSON or Resources).
## Each objective listens for a kind of event:
##   "collect"  -> EventBus.item_picked_up(item_id, amount)
##   "kill"     -> EventBus.enemy_killed(enemy_type)
##   "reach"    -> EventBus.location_reached(location_id)
## so gameplay code never calls the quest system directly.
##
##   QuestManager.start_quest(&"gather_wood")
##   QuestManager.quest_completed.connect(...)

signal quest_started(quest_id: StringName)
signal quest_progressed(quest_id: StringName)
signal quest_completed(quest_id: StringName)

enum Status { INACTIVE, ACTIVE, COMPLETED }

const QUESTS := {
	&"gather_wood": {
		"title": "Firewood",
		"description": "The innkeeper needs wood for the fire.",
		"objectives": [
			{"type": "collect", "target": "wood", "required": 5, "text": "Collect wood"},
		],
		"reward_gold": 20,
	},
	&"slime_trouble": {
		"title": "Slime Trouble",
		"description": "Slimes are eating the crops. Deal with them, then report to the village.",
		"objectives": [
			{"type": "kill", "target": "slime", "required": 3, "text": "Defeat slimes"},
			{"type": "reach", "target": "village", "required": 1, "text": "Return to the village"},
		],
		"reward_gold": 50,
	},
	&"merchant_errand": {
		"title": "The Merchant's Gem",
		"description": "Find a blue gem for the merchant.",
		"objectives": [
			{"type": "collect", "target": "gem", "required": 1, "text": "Find a blue gem"},
		],
		"reward_gold": 100,
	},
}

## quest_id -> {"status": Status, "progress": [int per objective]}
var _dicState := {}


func _ready() -> void:
	EventBus.item_picked_up.connect(func(strId: StringName, intAmount: int) -> void: _on_event("collect", strId, intAmount))
	EventBus.enemy_killed.connect(func(strType: StringName) -> void: _on_event("kill", strType, 1))
	EventBus.location_reached.connect(func(strId: StringName) -> void: _on_event("reach", strId, 1))


func start_quest(strQuestId: StringName) -> void:
	if not QUESTS.has(strQuestId):
		push_error("Unknown quest %s" % strQuestId)
		return
	if get_status(strQuestId) != Status.INACTIVE:
		return
	var objProgressArray := []
	for _dicObjective: Dictionary in QUESTS[strQuestId]["objectives"]:
		objProgressArray.append(0)
	_dicState[strQuestId] = {"status": Status.ACTIVE, "progress": objProgressArray}
	quest_started.emit(strQuestId)


func get_status(strQuestId: StringName) -> Status:
	if not _dicState.has(strQuestId):
		return Status.INACTIVE
	return _dicState[strQuestId]["status"]


func get_progress(strQuestId: StringName, intObjectiveIndex: int) -> int:
	if not _dicState.has(strQuestId):
		return 0
	return _dicState[strQuestId]["progress"][intObjectiveIndex]


func get_active_quests() -> Array[StringName]:
	var strOutArray: Array[StringName] = []
	for strId: StringName in _dicState:
		if _dicState[strId]["status"] == Status.ACTIVE:
			strOutArray.append(strId)
	return strOutArray


## Objectives are completed in order: only the first unfinished one counts.
func _on_event(strType: String, strTarget: StringName, intAmount: int) -> void:
	for strQuestId: StringName in get_active_quests():
		var objObjectiveArray: Array = QUESTS[strQuestId]["objectives"]
		var objProgressArray: Array = _dicState[strQuestId]["progress"]
		for intIndex in objObjectiveArray.size():
			var dicObj: Dictionary = objObjectiveArray[intIndex]
			if objProgressArray[intIndex] >= dicObj["required"]:
				continue  # already done, look at the next one
			if dicObj["type"] == strType and StringName(dicObj["target"]) == strTarget:
				objProgressArray[intIndex] = mini(objProgressArray[intIndex] + intAmount, dicObj["required"])
				quest_progressed.emit(strQuestId)
				_check_complete(strQuestId)
			break  # stop at the first unfinished objective


func _check_complete(strQuestId: StringName) -> void:
	var objObjectiveArray: Array = QUESTS[strQuestId]["objectives"]
	var objProgressArray: Array = _dicState[strQuestId]["progress"]
	for intIndex in objObjectiveArray.size():
		if objProgressArray[intIndex] < objObjectiveArray[intIndex]["required"]:
			return
	_dicState[strQuestId]["status"] = Status.COMPLETED
	GameState.intGold += QUESTS[strQuestId].get("reward_gold", 0)
	quest_completed.emit(strQuestId)


func reset() -> void:
	_dicState.clear()


func to_dict() -> Dictionary:
	var dicOut := {}
	for strId: StringName in _dicState:
		dicOut[String(strId)] = {"status": int(_dicState[strId]["status"]), "progress": _dicState[strId]["progress"].duplicate()}
	return dicOut


func from_dict(dicData: Dictionary) -> void:
	_dicState.clear()
	for strId: String in dicData:
		var objProgressArray := []
		for objObject: Variant in dicData[strId]["progress"]:
			objProgressArray.append(int(objObject))  # JSON numbers come back as floats
		_dicState[StringName(strId)] = {"status": int(dicData[strId]["status"]) as Status, "progress": objProgressArray}
