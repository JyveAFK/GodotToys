extends Control
## Inventory demo: the player's bag (GameState.objInventory) next to a chest
## (a second Inventory), so you can drag between two inventories.
##
## Using items is game logic, so it lives here, not in Inventory:
##   potions/apples heal, coins turn into gold, the rest just get described.

var _objChest := Inventory.new(12)
var _nodBagGrid: InventoryGridUI
var _nodLog := RichTextLabel.new()
var _nodStats := Label.new()
var _fltHealth := 50.0


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.1, 0.11, 0.13)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)

	var nodMargin := MarginContainer.new()
	nodMargin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for strSide: String in ["left", "right", "bottom"]:
		nodMargin.add_theme_constant_override("margin_" + strSide, 24)
	nodMargin.add_theme_constant_override("margin_top", 70)
	add_child(nodMargin)
	var nodRow := HBoxContainer.new()
	nodRow.add_theme_constant_override("separation", 32)
	nodMargin.add_child(nodRow)

	# Left column: the bag.
	var nodLeft := VBoxContainer.new()
	nodRow.add_child(nodLeft)
	nodLeft.add_child(_title("Your bag (GameState.inventory)"))
	_nodBagGrid = InventoryGridUI.new(GameState.objInventory, 6)
	_nodBagGrid.use_requested.connect(_use_item)
	nodLeft.add_child(_nodBagGrid)
	var nodButtons := HFlowContainer.new()
	nodButtons.custom_minimum_size.x = 400
	nodLeft.add_child(nodButtons)
	_button(nodButtons, "Add random item", _add_random)
	_button(nodButtons, "Add 30 wood", func() -> void: _add(&"wood", 30))
	_button(nodButtons, "Sort", func() -> void: GameState.objInventory.sort())  # lambda: inventory may be replaced on load
	_button(nodButtons, "Clear", func() -> void: GameState.objInventory.clear())
	_button(nodButtons, "Save (slot 9)", _save)
	_button(nodButtons, "Load (slot 9)", _load)
	_nodStats.add_theme_font_size_override("font_size", 18)
	nodLeft.add_child(_nodStats)

	# Right column: chest + log.
	var nodRight := VBoxContainer.new()
	nodRight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nodRow.add_child(nodRight)
	nodRight.add_child(_title("Chest (a separate Inventory)"))
	nodRight.add_child(InventoryGridUI.new(_objChest, 6))
	nodRight.add_child(_title("Log"))
	_nodLog.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_nodLog.bbcode_enabled = true
	_nodLog.scroll_following = true
	nodRight.add_child(_nodLog)

	for strId: StringName in [&"sword", &"gem", &"apple"]:
		_objChest.add_item(ItemDatabase.get_item(strId), 3 if strId == &"apple" else 1)
	if GameState.objInventory.count(&"potion") == 0:
		_add(&"potion", 3)
		_add(&"coin", 40)
	GameState.objInventory.item_added.connect(func(resItem: ItemData, intCount: int) -> void: _write("[color=lime]+%d %s[/color]" % [intCount, resItem.strDisplayName]))
	GameState.objInventory.item_removed.connect(func(resItem: ItemData, intCount: int) -> void: _write("[color=salmon]-%d %s[/color]" % [intCount, resItem.strDisplayName]))
	GameState.objInventory.changed.connect(_update_stats)
	EventBus.gold_changed.connect(func(_intGold: int) -> void: _update_stats())
	_update_stats()
	DemoOverlay.set_help("Drag items between slots and between bag/chest. Same items stack. Right-click to use, Shift+click to split. Hover for tooltips.")


func _title(strText: String) -> Label:
	var nodLabel := Label.new()
	nodLabel.text = strText
	nodLabel.add_theme_font_size_override("font_size", 20)
	return nodLabel


func _button(nodParent: Node, strText: String, objCallback: Callable) -> void:
	var nodButton := Button.new()
	nodButton.text = strText
	nodButton.pressed.connect(objCallback)
	nodParent.add_child(nodButton)


func _add(strId: StringName, intAmount: int) -> void:
	var intLeftover := GameState.objInventory.add_item(ItemDatabase.get_item(strId), intAmount)
	if intLeftover > 0:
		_write("[color=orange]Bag full - %d didn't fit[/color]" % intLeftover)


func _add_random() -> void:
	var resAllArray := ItemDatabase.get_all()
	var resItem: ItemData = resAllArray.pick_random()
	_add(resItem.strId, randi_range(1, resItem.intMaxStack))


func _use_item(intIndex: int) -> void:
	var objInv := GameState.objInventory
	var resItem := objInv.get_item_at(intIndex)
	if resItem == null:
		return
	match resItem.intType:
		ItemData.Type.CONSUMABLE:
			if _fltHealth >= 100.0:
				_write("Already at full health")
				return
			_fltHealth = minf(_fltHealth + resItem.fltHealAmount, 100.0)
			objInv.remove_at(intIndex)
			_write("Used %s, health now %d" % [resItem.strDisplayName, _fltHealth])
		ItemData.Type.CURRENCY:
			var intCount := objInv.get_amount_at(intIndex)
			objInv.remove_at(intIndex, intCount)
			GameState.intGold += intCount * resItem.intValue
			_write("Deposited %d coins" % intCount)
		_:
			_write("%s: %s" % [resItem.strDisplayName, resItem.strDescription])
	_update_stats()


func _save() -> void:
	var intErr := SaveManager.save_game(9)
	_write("Saved: %s" % error_string(intErr))


func _load() -> void:
	var intErr := SaveManager.load_game(9)
	_write("Loaded: %s" % error_string(intErr))
	# GameState.from_dict() made a NEW Inventory object: point the UI at it.
	_nodBagGrid.objInventory = GameState.objInventory
	GameState.objInventory.changed.connect(_update_stats)
	_update_stats()


func _update_stats() -> void:
	var intUsed := 0
	for intIndex in GameState.objInventory.size():
		if not GameState.objInventory.is_slot_empty(intIndex):
			intUsed += 1
	_nodStats.text = "Health %d/100   Gold %d   Slots %d/%d" % [_fltHealth, GameState.intGold, intUsed, GameState.objInventory.size()]


func _write(strText: String) -> void:
	_nodLog.append_text(strText + "\n")
