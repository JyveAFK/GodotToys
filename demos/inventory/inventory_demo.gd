extends Control
## Inventory demo: the player's bag (GameState.inventory) next to a chest
## (a second Inventory), so you can drag between two inventories.
##
## Using items is game logic, so it lives here, not in Inventory:
##   potions/apples heal, coins turn into gold, the rest just get described.

var _chest := Inventory.new(12)
var _bag_grid: InventoryGridUI
var _log := RichTextLabel.new()
var _stats := Label.new()
var _health := 50.0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.11, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 70)
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	margin.add_child(row)

	# Left column: the bag.
	var left := VBoxContainer.new()
	row.add_child(left)
	left.add_child(_title("Your bag (GameState.inventory)"))
	_bag_grid = InventoryGridUI.new(GameState.inventory, 6)
	_bag_grid.use_requested.connect(_use_item)
	left.add_child(_bag_grid)
	var buttons := HFlowContainer.new()
	buttons.custom_minimum_size.x = 400
	left.add_child(buttons)
	_button(buttons, "Add random item", _add_random)
	_button(buttons, "Add 30 wood", func() -> void: _add(&"wood", 30))
	_button(buttons, "Sort", func() -> void: GameState.inventory.sort())  # lambda: inventory may be replaced on load
	_button(buttons, "Clear", func() -> void: GameState.inventory.clear())
	_button(buttons, "Save (slot 9)", _save)
	_button(buttons, "Load (slot 9)", _load)
	_stats.add_theme_font_size_override("font_size", 18)
	left.add_child(_stats)

	# Right column: chest + log.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	right.add_child(_title("Chest (a separate Inventory)"))
	right.add_child(InventoryGridUI.new(_chest, 6))
	right.add_child(_title("Log"))
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.bbcode_enabled = true
	_log.scroll_following = true
	right.add_child(_log)

	for id in [&"sword", &"gem", &"apple"]:
		_chest.add_item(ItemDatabase.get_item(id), 3 if id == &"apple" else 1)
	if GameState.inventory.count(&"potion") == 0:
		_add(&"potion", 3)
		_add(&"coin", 40)
	GameState.inventory.item_added.connect(func(item: ItemData, n: int) -> void: _write("[color=lime]+%d %s[/color]" % [n, item.display_name]))
	GameState.inventory.item_removed.connect(func(item: ItemData, n: int) -> void: _write("[color=salmon]-%d %s[/color]" % [n, item.display_name]))
	GameState.inventory.changed.connect(_update_stats)
	EventBus.gold_changed.connect(func(_g: int) -> void: _update_stats())
	_update_stats()
	DemoOverlay.set_help("Drag items between slots and between bag/chest. Same items stack. Right-click to use, Shift+click to split. Hover for tooltips.")


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	return l


func _button(parent: Node, text: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(callback)
	parent.add_child(b)


func _add(id: StringName, amount: int) -> void:
	var leftover := GameState.inventory.add_item(ItemDatabase.get_item(id), amount)
	if leftover > 0:
		_write("[color=orange]Bag full - %d didn't fit[/color]" % leftover)


func _add_random() -> void:
	var all := ItemDatabase.get_all()
	var item: ItemData = all.pick_random()
	_add(item.id, randi_range(1, item.max_stack))


func _use_item(index: int) -> void:
	var inv := GameState.inventory
	var item := inv.get_item_at(index)
	if item == null:
		return
	match item.type:
		ItemData.Type.CONSUMABLE:
			if _health >= 100.0:
				_write("Already at full health")
				return
			_health = minf(_health + item.heal_amount, 100.0)
			inv.remove_at(index)
			_write("Used %s, health now %d" % [item.display_name, _health])
		ItemData.Type.CURRENCY:
			var n := inv.get_amount_at(index)
			inv.remove_at(index, n)
			GameState.gold += n * item.value
			_write("Deposited %d coins" % n)
		_:
			_write("%s: %s" % [item.display_name, item.description])
	_update_stats()


func _save() -> void:
	var err := SaveManager.save_game(9)
	_write("Saved: %s" % error_string(err))


func _load() -> void:
	var err := SaveManager.load_game(9)
	_write("Loaded: %s" % error_string(err))
	# GameState.from_dict() made a NEW Inventory object: point the UI at it.
	_bag_grid.inventory = GameState.inventory
	GameState.inventory.changed.connect(_update_stats)
	_update_stats()


func _update_stats() -> void:
	var used := 0
	for i in GameState.inventory.size():
		if not GameState.inventory.is_slot_empty(i):
			used += 1
	_stats.text = "Health %d/100   Gold %d   Slots %d/%d" % [_health, GameState.gold, used, GameState.inventory.size()]


func _write(text: String) -> void:
	_log.append_text(text + "\n")
