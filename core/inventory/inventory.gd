class_name Inventory
extends RefCounted
## Slot-based inventory model with stacking. No UI code in here.
##
## Separating the *model* (this) from the *view* (inventory_ui.gd) means the
## same inventory can be shown in a grid, a hotbar, a shop... and tested
## without any scene (see tests/run_tests.gd).
##
##   var inv := Inventory.new(20)
##   var leftover := inv.add_item(ItemDatabase.get_item(&"wood"), 15)
##   inv.remove_item(&"wood", 5)
##   inv.changed.connect(_refresh)

signal changed  ## Any slot changed. UI listens to this and redraws.
signal item_added(item: ItemData, amount: int)
signal item_removed(item: ItemData, amount: int)

## Each slot is {} (empty) or {"item": ItemData, "amount": int}.
var slots: Array[Dictionary] = []


func _init(size := 20) -> void:
	slots.resize(size)
	for i in size:
		slots[i] = {}


func size() -> int:
	return slots.size()


func is_slot_empty(index: int) -> bool:
	return slots[index].is_empty()


func get_item_at(index: int) -> ItemData:
	return slots[index].get("item")


func get_amount_at(index: int) -> int:
	return slots[index].get("amount", 0)


## Adds items, filling existing stacks first, then empty slots.
## Returns how many did NOT fit (0 = everything was added).
func add_item(item: ItemData, amount := 1) -> int:
	if item == null or amount <= 0:
		return amount
	var remaining := amount
	# 1. Top up existing stacks of the same item.
	if item.is_stackable():
		for slot in slots:
			if remaining == 0:
				break
			if not slot.is_empty() and slot.item == item and slot.amount < item.max_stack:
				var add := mini(item.max_stack - slot.amount, remaining)
				slot.amount += add
				remaining -= add
	# 2. Use empty slots.
	for i in slots.size():
		if remaining == 0:
			break
		if slots[i].is_empty():
			var add := mini(item.max_stack, remaining)
			slots[i] = {"item": item, "amount": add}
			remaining -= add
	var added := amount - remaining
	if added > 0:
		item_added.emit(item, added)
		changed.emit()
	return remaining


## Removes up to `amount` of an item by id. Returns how many were removed.
func remove_item(item_id: StringName, amount := 1) -> int:
	var removed := 0
	# Remove from the last stacks first so the first slot stays "full".
	for i in range(slots.size() - 1, -1, -1):
		if removed == amount:
			break
		var slot := slots[i]
		if slot.is_empty() or slot.item.id != item_id:
			continue
		var take := mini(slot.amount, amount - removed)
		slot.amount -= take
		removed += take
		var item: ItemData = slot.item
		if slot.amount <= 0:
			slots[i] = {}
		if take > 0:
			item_removed.emit(item, take)
	if removed > 0:
		changed.emit()
	return removed


## Removes `amount` from a specific slot.
func remove_at(index: int, amount := 1) -> void:
	var slot := slots[index]
	if slot.is_empty():
		return
	var item: ItemData = slot.item
	var take := mini(amount, slot.amount)
	slot.amount -= take
	if slot.amount <= 0:
		slots[index] = {}
	item_removed.emit(item, take)
	changed.emit()


func first_empty_slot() -> int:
	for i in slots.size():
		if slots[i].is_empty():
			return i
	return -1


func count(item_id: StringName) -> int:
	var total := 0
	for slot in slots:
		if not slot.is_empty() and slot.item.id == item_id:
			total += slot.amount
	return total


func has(item_id: StringName, amount := 1) -> bool:
	return count(item_id) >= amount


## Drag & drop logic: merge stacks of the same item, otherwise swap.
func move(from: int, to: int) -> void:
	if from == to or slots[from].is_empty():
		return
	var a := slots[from]
	var b := slots[to]
	if not b.is_empty() and a.item == b.item and a.item.is_stackable():
		var space: int = a.item.max_stack - b.amount
		var moved := mini(space, a.amount)
		b.amount += moved
		a.amount -= moved
		if a.amount <= 0:
			slots[from] = {}
	else:
		slots[from] = b
		slots[to] = a
	changed.emit()


## Splits half a stack into the first empty slot. Returns the new slot or -1.
func split(index: int) -> int:
	var slot := slots[index]
	if slot.is_empty() or slot.amount < 2:
		return -1
	var empty := first_empty_slot()
	if empty == -1:
		return -1
	var half: int = slot.amount / 2
	slot.amount -= half
	slots[empty] = {"item": slot.item, "amount": half}
	changed.emit()
	return empty


## Sorts by type, then name, and re-stacks.
func sort() -> void:
	var totals := {}  # ItemData -> amount
	for slot in slots:
		if not slot.is_empty():
			totals[slot.item] = totals.get(slot.item, 0) + slot.amount
	var items: Array = totals.keys()
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool:
		if a.type != b.type:
			return a.type < b.type
		return a.display_name < b.display_name)
	for i in slots.size():
		slots[i] = {}
	for item: ItemData in items:
		_add_silent(item, totals[item])
	changed.emit()


func _add_silent(item: ItemData, amount: int) -> void:
	var remaining := amount
	for i in slots.size():
		if remaining == 0:
			return
		if slots[i].is_empty():
			var add := mini(item.max_stack, remaining)
			slots[i] = {"item": item, "amount": add}
			remaining -= add


func clear() -> void:
	for i in slots.size():
		slots[i] = {}
	changed.emit()


## Save as ids + amounts (JSON-safe). Empty slots are kept so layout survives.
func to_dict() -> Dictionary:
	var arr := []
	for slot in slots:
		arr.append({} if slot.is_empty() else {"id": String(slot.item.id), "amount": slot.amount})
	return {"size": slots.size(), "slots": arr}


func from_dict(d: Dictionary) -> void:
	var saved: Array = d.get("slots", [])
	slots.resize(int(d.get("size", slots.size())))
	for i in slots.size():
		slots[i] = {}
		if i >= saved.size() or saved[i].is_empty():
			continue
		var item := ItemDatabase.get_item(StringName(saved[i]["id"]))
		if item == null:
			push_warning("Inventory: unknown item id '%s' in save, skipped" % saved[i]["id"])
			continue
		slots[i] = {"item": item, "amount": int(saved[i]["amount"])}
	changed.emit()
