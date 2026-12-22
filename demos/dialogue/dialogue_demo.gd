extends Control
## Dialogue demo. Talk to the merchant (shop, a gift, a quest, a turn-in) and
## the guard (choices that depend on flags set by the merchant and on gold).
## The state panel shows flags/gold changing as you talk.

var _objRunner := DialogueRunner.new()
var _nodBox := DialogueBox.new()
var _nodState := Label.new()
var _nodButtons := VBoxContainer.new()


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.14, 0.13, 0.16)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)

	_nodButtons.position = Vector2(40, 90)
	_nodButtons.add_theme_constant_override("separation", 8)
	add_child(_nodButtons)
	_add_button("Talk to the Merchant", "res://demos/dialogue/merchant.json")
	_add_button("Talk to the Guard", "res://demos/dialogue/guard.json")
	var nodGem := Button.new()
	nodGem.text = "(cheat) Find a gem"
	nodGem.pressed.connect(func() -> void:
		GameState.objInventory.add_item(ItemDatabase.get_item(&"gem"))
		EventBus.item_picked_up.emit(&"gem", 1))
	_nodButtons.add_child(nodGem)
	var nodReset := Button.new()
	nodReset.text = "Reset game state"
	nodReset.pressed.connect(GameState.reset)
	_nodButtons.add_child(nodReset)

	_nodState.position = Vector2(420, 90)
	_nodState.add_theme_font_size_override("font_size", 16)
	add_child(_nodState)

	add_child(_nodBox)
	_nodBox.bind(_objRunner)
	_objRunner.started.connect(func(_strId: StringName) -> void: _set_buttons_enabled(false))
	_objRunner.finished.connect(func(_strId: StringName) -> void: _set_buttons_enabled(true))
	DemoOverlay.set_help("Click an NPC to talk. Space/click to continue, number keys or click to choose.")


func _add_button(strText: String, strPath: String) -> void:
	var nodButton := Button.new()
	nodButton.text = strText
	nodButton.pressed.connect(func() -> void: _objRunner.start(strPath))
	_nodButtons.add_child(nodButton)


func _set_buttons_enabled(bolEnabled: bool) -> void:
	for nodNode in _nodButtons.get_children():
		(nodNode as Button).disabled = not bolEnabled


func _process(_fltDelta: float) -> void:
	var strFlagArray: Array[String] = []
	for strFlag: StringName in GameState.dicFlags:
		if GameState.dicFlags[strFlag]:
			strFlagArray.append(String(strFlag))
	var strQuestArray: Array[String] = []
	for strId: StringName in QuestManager.QUESTS:
		strQuestArray.append("%s: %s" % [strId, QuestManager.Status.keys()[QuestManager.get_status(strId)]])
	_nodState.text = "Gold: %d\nGems: %d   Apples: %d\nFlags: %s\nQuests:\n  %s" % [
		GameState.intGold, GameState.objInventory.count(&"gem"), GameState.objInventory.count(&"apple"),
		", ".join(strFlagArray) if not strFlagArray.is_empty() else "(none)", "\n  ".join(strQuestArray)]
