extends Node
## Global game data that should survive scene changes - autoloaded as `GameState`.
##
## Scenes are destroyed when you call change_scene_to_*(), so anything that must
## persist between levels (gold, flags, inventory, quest progress) lives in an
## autoload like this. SaveManager serializes it via to_dict()/from_dict().

var strPlayerName := "Player"
var intGold := 0:
	set(intValue):
		intGold = maxi(intValue, 0)
		EventBus.gold_changed.emit(intGold)
var fltPlayTime := 0.0  ## seconds, counted in _process
var dicFlags := {}  ## StringName -> bool, for story/dialogue state
var objInventory: Inventory = Inventory.new(24)


func _process(fltDelta: float) -> void:
	if not get_tree().paused:
		fltPlayTime += fltDelta


func set_flag(strFlag: StringName, bolValue := true) -> void:
	dicFlags[strFlag] = bolValue
	EventBus.flag_changed.emit(strFlag, bolValue)


func has_flag(strFlag: StringName) -> bool:
	return dicFlags.get(strFlag, false)


func reset() -> void:
	strPlayerName = "Player"
	intGold = 0
	fltPlayTime = 0.0
	dicFlags.clear()
	objInventory = Inventory.new(24)
	QuestManager.reset()


## JSON-safe snapshot. Only plain types: no Objects, no Vector3 (see SaveManager helpers).
func to_dict() -> Dictionary:
	return {
		"player_name": strPlayerName,
		"gold": intGold,
		"play_time": fltPlayTime,
		"flags": dicFlags.duplicate(),
		"inventory": objInventory.to_dict(),
		"quests": QuestManager.to_dict(),
	}


func from_dict(dicData: Dictionary) -> void:
	strPlayerName = dicData.get("player_name", "Player")
	intGold = int(dicData.get("gold", 0))
	fltPlayTime = float(dicData.get("play_time", 0.0))
	dicFlags.clear()
	var dicSavedFlags: Dictionary = dicData.get("flags", {})
	for strFlag: String in dicSavedFlags:
		dicFlags[StringName(strFlag)] = bool(dicSavedFlags[strFlag])
	objInventory = Inventory.new(24)
	objInventory.from_dict(dicData.get("inventory", {}))
	QuestManager.from_dict(dicData.get("quests", {}))
