extends Control
## Quest demo. The buttons on the left fire EventBus signals exactly like real
## gameplay would (a pickup, a kill, entering a trigger area). The quest log
## never talks to those systems - it only listens to QuestManager.

var _log_box := VBoxContainer.new()
var _events := RichTextLabel.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.12, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.position = Vector2(30, 80)
	row.add_theme_constant_override("separation", 40)
	add_child(row)

	var left := VBoxContainer.new()
	row.add_child(left)
	left.add_child(_label("Simulate gameplay events", 20))
	_event_button(left, "Pick up wood", func() -> void: EventBus.item_picked_up.emit(&"wood", 1))
	_event_button(left, "Kill a slime", func() -> void: EventBus.enemy_killed.emit(&"slime"))
	_event_button(left, "Enter the village", func() -> void: EventBus.location_reached.emit(&"village"))
	_event_button(left, "Find a gem", func() -> void: EventBus.item_picked_up.emit(&"gem", 1))
	left.add_child(HSeparator.new())
	left.add_child(_label("Start quests", 20))
	for id: StringName in QuestManager.QUESTS:
		_event_button(left, "Start: " + QuestManager.QUESTS[id]["title"], QuestManager.start_quest.bind(id))
	_event_button(left, "Reset all", func() -> void:
		QuestManager.reset()
		_refresh())

	var mid := VBoxContainer.new()
	mid.custom_minimum_size.x = 420
	row.add_child(mid)
	mid.add_child(_label("Quest log", 20))
	mid.add_child(_log_box)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(320, 500)
	row.add_child(right)
	right.add_child(_label("Signals received", 20))
	_events.bbcode_enabled = true
	_events.scroll_following = true
	_events.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_events)

	QuestManager.quest_started.connect(func(id: StringName) -> void: _on_quest_signal("started", id))
	QuestManager.quest_progressed.connect(func(id: StringName) -> void: _on_quest_signal("progressed", id))
	QuestManager.quest_completed.connect(func(id: StringName) -> void: _on_quest_signal("[color=gold]completed[/color]", id))
	_refresh()
	DemoOverlay.set_help("Start a quest, then fire events. Objectives complete in order. Rewards go to GameState.gold.")


func _on_quest_signal(what: String, id: StringName) -> void:
	_events.append_text("quest_%s(%s)\n" % [what, id])
	_refresh()


func _refresh() -> void:
	for c in _log_box.get_children():
		c.queue_free()
	for id: StringName in QuestManager.QUESTS:
		var q: Dictionary = QuestManager.QUESTS[id]
		var status := QuestManager.get_status(id)
		var color: String = ["gray", "white", "gold"][status]
		var text := "[b][color=%s]%s[/color][/b]  (%s)\n[i]%s[/i]\n" % [color, q["title"], QuestManager.Status.keys()[status].capitalize(), q["description"]]
		var objectives: Array = q["objectives"]
		for i in objectives.size():
			var o: Dictionary = objectives[i]
			var done := QuestManager.get_progress(id, i)
			var check := "[x]" if done >= o["required"] else "[ ]"
			text += "  %s %s %d/%d\n" % [check, o["text"], done, o["required"]]
		text += "  Reward: %d gold\n" % q.get("reward_gold", 0)
		var rtl := RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = true
		rtl.text = text
		_log_box.add_child(rtl)
	var gold := _label("Gold: %d" % GameState.gold, 18)
	_log_box.add_child(gold)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


func _event_button(parent: Node, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
