extends Control
## Quest demo. The buttons on the left fire EventBus signals exactly like real
## gameplay would (a pickup, a kill, entering a trigger area). The quest log
## never talks to those systems - it only listens to QuestManager.

var _nodLogBox := VBoxContainer.new()
var _nodEvents := RichTextLabel.new()


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.12, 0.12, 0.1)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)
	var nodRow := HBoxContainer.new()
	nodRow.position = Vector2(30, 80)
	nodRow.add_theme_constant_override("separation", 40)
	add_child(nodRow)

	var nodLeft := VBoxContainer.new()
	nodRow.add_child(nodLeft)
	nodLeft.add_child(_label("Simulate gameplay events", 20))
	_event_button(nodLeft, "Pick up wood", func() -> void: EventBus.item_picked_up.emit(&"wood", 1))
	_event_button(nodLeft, "Kill a slime", func() -> void: EventBus.enemy_killed.emit(&"slime"))
	_event_button(nodLeft, "Enter the village", func() -> void: EventBus.location_reached.emit(&"village"))
	_event_button(nodLeft, "Find a gem", func() -> void: EventBus.item_picked_up.emit(&"gem", 1))
	nodLeft.add_child(HSeparator.new())
	nodLeft.add_child(_label("Start quests", 20))
	for strId: StringName in QuestManager.QUESTS:
		_event_button(nodLeft, "Start: " + QuestManager.QUESTS[strId]["title"], QuestManager.start_quest.bind(strId))
	_event_button(nodLeft, "Reset all", func() -> void:
		QuestManager.reset()
		_refresh())

	var nodMid := VBoxContainer.new()
	nodMid.custom_minimum_size.x = 420
	nodRow.add_child(nodMid)
	nodMid.add_child(_label("Quest log", 20))
	nodMid.add_child(_nodLogBox)

	var nodRight := VBoxContainer.new()
	nodRight.custom_minimum_size = Vector2(320, 500)
	nodRow.add_child(nodRight)
	nodRight.add_child(_label("Signals received", 20))
	_nodEvents.bbcode_enabled = true
	_nodEvents.scroll_following = true
	_nodEvents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nodRight.add_child(_nodEvents)

	QuestManager.quest_started.connect(func(strId: StringName) -> void: _on_quest_signal("started", strId))
	QuestManager.quest_progressed.connect(func(strId: StringName) -> void: _on_quest_signal("progressed", strId))
	QuestManager.quest_completed.connect(func(strId: StringName) -> void: _on_quest_signal("[color=gold]completed[/color]", strId))
	_refresh()
	DemoOverlay.set_help("Start a quest, then fire events. Objectives complete in order. Rewards go to GameState.gold.")


func _on_quest_signal(strWhat: String, strId: StringName) -> void:
	_nodEvents.append_text("quest_%s(%s)\n" % [strWhat, strId])
	_refresh()


func _refresh() -> void:
	for nodNode in _nodLogBox.get_children():
		nodNode.queue_free()
	for strId: StringName in QuestManager.QUESTS:
		var dicQuest: Dictionary = QuestManager.QUESTS[strId]
		var intStatus := QuestManager.get_status(strId)
		var strColor: String = ["gray", "white", "gold"][intStatus]
		var strText := "[b][color=%s]%s[/color][/b]  (%s)\n[i]%s[/i]\n" % [strColor, dicQuest["title"], QuestManager.Status.keys()[intStatus].capitalize(), dicQuest["description"]]
		var objObjectiveArray: Array = dicQuest["objectives"]
		for intIndex in objObjectiveArray.size():
			var dicObjective: Dictionary = objObjectiveArray[intIndex]
			var intDone := QuestManager.get_progress(strId, intIndex)
			var strCheck := "[x]" if intDone >= dicObjective["required"] else "[ ]"
			strText += "  %s %s %d/%d\n" % [strCheck, dicObjective["text"], intDone, dicObjective["required"]]
		strText += "  Reward: %d gold\n" % dicQuest.get("reward_gold", 0)
		var nodRtl := RichTextLabel.new()
		nodRtl.bbcode_enabled = true
		nodRtl.fit_content = true
		nodRtl.text = strText
		_nodLogBox.add_child(nodRtl)
	var nodGold := _label("Gold: %d" % GameState.intGold, 18)
	_nodLogBox.add_child(nodGold)


func _label(strText: String, intSize: int) -> Label:
	var nodLabel := Label.new()
	nodLabel.text = strText
	nodLabel.add_theme_font_size_override("font_size", intSize)
	return nodLabel


func _event_button(nodParent: Node, strText: String, objCallable: Callable) -> void:
	var nodButton := Button.new()
	nodButton.text = strText
	nodButton.pressed.connect(objCallable)
	nodParent.add_child(nodButton)
