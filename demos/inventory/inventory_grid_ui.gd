class_name InventoryGridUI
extends GridContainer
## Shows an Inventory as a grid of InventorySlotUI. Redraws when the model
## emits `changed`. Pass any Inventory - the player's, a chest's, a shop's.

signal use_requested(index: int)

var objInventory: Inventory:
	set(objValue):
		if objInventory and objInventory.changed.is_connected(_refresh):
			objInventory.changed.disconnect(_refresh)
		objInventory = objValue
		if is_node_ready():
			_rebuild()

var _nodSlotArray: Array[InventorySlotUI] = []


func _init(objInv: Inventory = null, intCols := 6) -> void:
	objInventory = objInv
	columns = intCols


func _ready() -> void:
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	_rebuild()


func _rebuild() -> void:
	for nodInventorySlotUI in _nodSlotArray:
		nodInventorySlotUI.queue_free()
	_nodSlotArray.clear()
	if objInventory == null:
		return
	for intIndex in objInventory.size():
		var nodSlot := InventorySlotUI.new(objInventory, intIndex)
		nodSlot.use_requested.connect(use_requested.emit)
		add_child(nodSlot)
		_nodSlotArray.append(nodSlot)
	objInventory.changed.connect(_refresh)


func _refresh() -> void:
	for nodInventorySlotUI in _nodSlotArray:
		nodInventorySlotUI.refresh()
