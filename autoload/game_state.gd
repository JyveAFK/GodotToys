extends Node
## Global game data that should survive scene changes - autoloaded as `GameState`.
##
## Scenes are destroyed when you call change_scene_to_*(), so anything that must
## persist between levels (gold, flags, inventory, quest progress) lives in an
## autoload like this. SaveManager serializes it via to_dict()/from_dict().

var player_name := "Player"
var gold := 0:
	set(value):
		gold = maxi(value, 0)
		EventBus.gold_changed.emit(gold)
var play_time := 0.0  ## seconds, counted in _process
var flags := {}  ## StringName -> bool, for story/dialogue state
var inventory: Inventory = Inventory.new(24)


func _process(delta: float) -> void:
	if not get_tree().paused:
		play_time += delta


func set_flag(flag: StringName, value := true) -> void:
	flags[flag] = value
	EventBus.flag_changed.emit(flag, value)


func has_flag(flag: StringName) -> bool:
	return flags.get(flag, false)


func reset() -> void:
	player_name = "Player"
	gold = 0
	play_time = 0.0
	flags.clear()
	inventory = Inventory.new(24)
	QuestManager.reset()


## JSON-safe snapshot. Only plain types: no Objects, no Vector3 (see SaveManager helpers).
func to_dict() -> Dictionary:
	return {
		"player_name": player_name,
		"gold": gold,
		"play_time": play_time,
		"flags": flags.duplicate(),
		"inventory": inventory.to_dict(),
		"quests": QuestManager.to_dict(),
	}


func from_dict(d: Dictionary) -> void:
	player_name = d.get("player_name", "Player")
	gold = int(d.get("gold", 0))
	play_time = float(d.get("play_time", 0.0))
	flags.clear()
	var saved_flags: Dictionary = d.get("flags", {})
	for k: String in saved_flags:
		flags[StringName(k)] = bool(saved_flags[k])
	inventory = Inventory.new(24)
	inventory.from_dict(d.get("inventory", {}))
	QuestManager.from_dict(d.get("quests", {}))
