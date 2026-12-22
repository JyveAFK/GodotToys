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
var _state := {}


func _ready() -> void:
	EventBus.item_picked_up.connect(func(id: StringName, amount: int) -> void: _on_event("collect", id, amount))
	EventBus.enemy_killed.connect(func(type: StringName) -> void: _on_event("kill", type, 1))
	EventBus.location_reached.connect(func(id: StringName) -> void: _on_event("reach", id, 1))


func start_quest(quest_id: StringName) -> void:
	if not QUESTS.has(quest_id):
		push_error("Unknown quest %s" % quest_id)
		return
	if get_status(quest_id) != Status.INACTIVE:
		return
	var progress := []
	for _o in QUESTS[quest_id]["objectives"]:
		progress.append(0)
	_state[quest_id] = {"status": Status.ACTIVE, "progress": progress}
	quest_started.emit(quest_id)


func get_status(quest_id: StringName) -> Status:
	if not _state.has(quest_id):
		return Status.INACTIVE
	return _state[quest_id]["status"]


func get_progress(quest_id: StringName, objective_index: int) -> int:
	if not _state.has(quest_id):
		return 0
	return _state[quest_id]["progress"][objective_index]


func get_active_quests() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _state:
		if _state[id]["status"] == Status.ACTIVE:
			out.append(id)
	return out


## Objectives are completed in order: only the first unfinished one counts.
func _on_event(type: String, target: StringName, amount: int) -> void:
	for quest_id: StringName in get_active_quests():
		var objectives: Array = QUESTS[quest_id]["objectives"]
		var progress: Array = _state[quest_id]["progress"]
		for i in objectives.size():
			var obj: Dictionary = objectives[i]
			if progress[i] >= obj["required"]:
				continue  # already done, look at the next one
			if obj["type"] == type and StringName(obj["target"]) == target:
				progress[i] = mini(progress[i] + amount, obj["required"])
				quest_progressed.emit(quest_id)
				_check_complete(quest_id)
			break  # stop at the first unfinished objective


func _check_complete(quest_id: StringName) -> void:
	var objectives: Array = QUESTS[quest_id]["objectives"]
	var progress: Array = _state[quest_id]["progress"]
	for i in objectives.size():
		if progress[i] < objectives[i]["required"]:
			return
	_state[quest_id]["status"] = Status.COMPLETED
	GameState.gold += QUESTS[quest_id].get("reward_gold", 0)
	quest_completed.emit(quest_id)


func reset() -> void:
	_state.clear()


func to_dict() -> Dictionary:
	var out := {}
	for id: StringName in _state:
		out[String(id)] = {"status": int(_state[id]["status"]), "progress": _state[id]["progress"].duplicate()}
	return out


func from_dict(d: Dictionary) -> void:
	_state.clear()
	for id: String in d:
		var progress := []
		for p: Variant in d[id]["progress"]:
			progress.append(int(p))  # JSON numbers come back as floats
		_state[StringName(id)] = {"status": int(d[id]["status"]) as Status, "progress": progress}
