extends Control
## Dialogue demo. Talk to the merchant (shop, a gift, a quest, a turn-in) and
## the guard (choices that depend on flags set by the merchant and on gold).
## The state panel shows flags/gold changing as you talk.

var _runner := DialogueRunner.new()
var _box := DialogueBox.new()
var _state := Label.new()
var _buttons := VBoxContainer.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.14, 0.13, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_buttons.position = Vector2(40, 90)
	_buttons.add_theme_constant_override("separation", 8)
	add_child(_buttons)
	_add_button("Talk to the Merchant", "res://demos/dialogue/merchant.json")
	_add_button("Talk to the Guard", "res://demos/dialogue/guard.json")
	var gem := Button.new()
	gem.text = "(cheat) Find a gem"
	gem.pressed.connect(func() -> void:
		GameState.inventory.add_item(ItemDatabase.get_item(&"gem"))
		EventBus.item_picked_up.emit(&"gem", 1))
	_buttons.add_child(gem)
	var reset := Button.new()
	reset.text = "Reset game state"
	reset.pressed.connect(GameState.reset)
	_buttons.add_child(reset)

	_state.position = Vector2(420, 90)
	_state.add_theme_font_size_override("font_size", 16)
	add_child(_state)

	add_child(_box)
	_box.bind(_runner)
	_runner.started.connect(func(_id: StringName) -> void: _set_buttons_enabled(false))
	_runner.finished.connect(func(_id: StringName) -> void: _set_buttons_enabled(true))
	DemoOverlay.set_help("Click an NPC to talk. Space/click to continue, number keys or click to choose.")


func _add_button(text: String, path: String) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void: _runner.start(path))
	_buttons.add_child(b)


func _set_buttons_enabled(enabled: bool) -> void:
	for b in _buttons.get_children():
		(b as Button).disabled = not enabled


func _process(_delta: float) -> void:
	var flags: Array[String] = []
	for f: StringName in GameState.flags:
		if GameState.flags[f]:
			flags.append(String(f))
	var quests: Array[String] = []
	for id: StringName in QuestManager.QUESTS:
		quests.append("%s: %s" % [id, QuestManager.Status.keys()[QuestManager.get_status(id)]])
	_state.text = "Gold: %d\nGems: %d   Apples: %d\nFlags: %s\nQuests:\n  %s" % [
		GameState.gold, GameState.inventory.count(&"gem"), GameState.inventory.count(&"apple"),
		", ".join(flags) if not flags.is_empty() else "(none)", "\n  ".join(quests)]
