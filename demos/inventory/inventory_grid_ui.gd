class_name InventoryGridUI
extends GridContainer
## Shows an Inventory as a grid of InventorySlotUI. Redraws when the model
## emits `changed`. Pass any Inventory - the player's, a chest's, a shop's.

signal use_requested(index: int)

var inventory: Inventory:
	set(value):
		if inventory and inventory.changed.is_connected(_refresh):
			inventory.changed.disconnect(_refresh)
		inventory = value
		if is_node_ready():
			_rebuild()

var _slots: Array[InventorySlotUI] = []


func _init(inv: Inventory = null, cols := 6) -> void:
	inventory = inv
	columns = cols


func _ready() -> void:
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	_rebuild()


func _rebuild() -> void:
	for s in _slots:
		s.queue_free()
	_slots.clear()
	if inventory == null:
		return
	for i in inventory.size():
		var slot := InventorySlotUI.new(inventory, i)
		slot.use_requested.connect(use_requested.emit)
		add_child(slot)
		_slots.append(slot)
	inventory.changed.connect(_refresh)


func _refresh() -> void:
	for s in _slots:
		s.refresh()
