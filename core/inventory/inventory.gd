class_name Inventory
extends RefCounted
## Slot-based inventory model with stacking. No UI code in here.
##
## Separating the *model* (this) from the *view* (demos/inventory/inventory_grid_ui.gd
## and inventory_slot_ui.gd) means the same inventory can be shown in a grid, a
## hotbar, a shop... and tested without any scene (see tests/run_tests.gd).
##
##   var objInv := Inventory.new(20)
##   var intLeftover := objInv.add_item(ItemDatabase.get_item(&"wood"), 15)
##   objInv.remove_item(&"wood", 5)
##   objInv.changed.connect(_refresh)

signal changed  ## Any slot changed. UI listens to this and redraws.
signal item_added(item: ItemData, amount: int)
signal item_removed(item: ItemData, amount: int)

## Each slot is {} (empty) or {"item": ItemData, "amount": int}.
var dicSlotArray: Array[Dictionary] = []


func _init(intSize := 20) -> void:
	dicSlotArray.resize(intSize)
	for intIndex in intSize:
		dicSlotArray[intIndex] = {}


func size() -> int:
	return dicSlotArray.size()


func is_slot_empty(intIndex: int) -> bool:
	return dicSlotArray[intIndex].is_empty()


func get_item_at(intIndex: int) -> ItemData:
	return dicSlotArray[intIndex].get("item")


func get_amount_at(intIndex: int) -> int:
	return dicSlotArray[intIndex].get("amount", 0)


## Adds items, filling existing stacks first, then empty slots.
## Returns how many did NOT fit (0 = everything was added).
func add_item(resItem: ItemData, intAmount := 1) -> int:
	if resItem == null or intAmount <= 0:
		return intAmount
	var intRemaining := intAmount
	# 1. Top up existing stacks of the same item.
	if resItem.is_stackable():
		for dicSlot in dicSlotArray:
			if intRemaining == 0:
				break
			if not dicSlot.is_empty() and dicSlot.item == resItem and dicSlot.amount < resItem.intMaxStack:
				var intAdd := mini(resItem.intMaxStack - dicSlot.amount, intRemaining)
				dicSlot.amount += intAdd
				intRemaining -= intAdd
	# 2. Use empty slots.
	for intIndex in dicSlotArray.size():
		if intRemaining == 0:
			break
		if dicSlotArray[intIndex].is_empty():
			var intAdd := mini(resItem.intMaxStack, intRemaining)
			dicSlotArray[intIndex] = {"item": resItem, "amount": intAdd}
			intRemaining -= intAdd
	var intAdded := intAmount - intRemaining
	if intAdded > 0:
		item_added.emit(resItem, intAdded)
		changed.emit()
	return intRemaining


## Removes up to `intAmount` of an item by id. Returns how many were removed.
func remove_item(strItemId: StringName, intAmount := 1) -> int:
	var intRemoved := 0
	# Remove from the last stacks first so the first slot stays "full".
	for intIndex in range(dicSlotArray.size() - 1, -1, -1):
		if intRemoved == intAmount:
			break
		var dicSlot := dicSlotArray[intIndex]
		if dicSlot.is_empty() or dicSlot.item.strId != strItemId:
			continue
		var intTake := mini(dicSlot.amount, intAmount - intRemoved)
		dicSlot.amount -= intTake
		intRemoved += intTake
		var resItem: ItemData = dicSlot.item
		if dicSlot.amount <= 0:
			dicSlotArray[intIndex] = {}
		if intTake > 0:
			item_removed.emit(resItem, intTake)
	if intRemoved > 0:
		changed.emit()
	return intRemoved


## Removes `intAmount` from a specific slot.
func remove_at(intIndex: int, intAmount := 1) -> void:
	var dicSlot := dicSlotArray[intIndex]
	if dicSlot.is_empty():
		return
	var resItem: ItemData = dicSlot.item
	var intTake := mini(intAmount, dicSlot.amount)
	dicSlot.amount -= intTake
	if dicSlot.amount <= 0:
		dicSlotArray[intIndex] = {}
	item_removed.emit(resItem, intTake)
	changed.emit()


func first_empty_slot() -> int:
	for intIndex in dicSlotArray.size():
		if dicSlotArray[intIndex].is_empty():
			return intIndex
	return -1


func count(strItemId: StringName) -> int:
	var intTotal := 0
	for dicSlot in dicSlotArray:
		if not dicSlot.is_empty() and dicSlot.item.strId == strItemId:
			intTotal += dicSlot.amount
	return intTotal


func has(strItemId: StringName, intAmount := 1) -> bool:
	return count(strItemId) >= intAmount


## Drag & drop logic: merge stacks of the same item, otherwise swap.
func move(intFrom: int, intTo: int) -> void:
	if intFrom == intTo or dicSlotArray[intFrom].is_empty():
		return
	var dicFromSlot := dicSlotArray[intFrom]
	var dicToSlot := dicSlotArray[intTo]
	if not dicToSlot.is_empty() and dicFromSlot.item == dicToSlot.item and dicFromSlot.item.is_stackable():
		var intSpace: int = dicFromSlot.item.intMaxStack - dicToSlot.amount
		var intMoved := mini(intSpace, dicFromSlot.amount)
		dicToSlot.amount += intMoved
		dicFromSlot.amount -= intMoved
		if dicFromSlot.amount <= 0:
			dicSlotArray[intFrom] = {}
	else:
		dicSlotArray[intFrom] = dicToSlot
		dicSlotArray[intTo] = dicFromSlot
	changed.emit()


## Splits half a stack into the first empty slot. Returns the new slot or -1.
func split(intIndex: int) -> int:
	var dicSlot := dicSlotArray[intIndex]
	if dicSlot.is_empty() or dicSlot.amount < 2:
		return -1
	var intEmpty := first_empty_slot()
	if intEmpty == -1:
		return -1
	var intHalf: int = dicSlot.amount / 2
	dicSlot.amount -= intHalf
	dicSlotArray[intEmpty] = {"item": dicSlot.item, "amount": intHalf}
	changed.emit()
	return intEmpty


## Sorts by type, then name, and re-stacks.
func sort() -> void:
	var dicTotals := {}  # ItemData -> amount
	for dicSlot in dicSlotArray:
		if not dicSlot.is_empty():
			dicTotals[dicSlot.item] = dicTotals.get(dicSlot.item, 0) + dicSlot.amount
	var objItemArray: Array = dicTotals.keys()
	objItemArray.sort_custom(func(resItemA: ItemData, resItemB: ItemData) -> bool:
		if resItemA.intType != resItemB.intType:
			return resItemA.intType < resItemB.intType
		return resItemA.strDisplayName < resItemB.strDisplayName)
	for intIndex in dicSlotArray.size():
		dicSlotArray[intIndex] = {}
	for resItem: ItemData in objItemArray:
		_add_silent(resItem, dicTotals[resItem])
	changed.emit()


func _add_silent(resItem: ItemData, intAmount: int) -> void:
	var intRemaining := intAmount
	for intIndex in dicSlotArray.size():
		if intRemaining == 0:
			return
		if dicSlotArray[intIndex].is_empty():
			var intAdd := mini(resItem.intMaxStack, intRemaining)
			dicSlotArray[intIndex] = {"item": resItem, "amount": intAdd}
			intRemaining -= intAdd


func clear() -> void:
	for intIndex in dicSlotArray.size():
		dicSlotArray[intIndex] = {}
	changed.emit()


## Save as ids + amounts (JSON-safe). Empty slots are kept so layout survives.
func to_dict() -> Dictionary:
	var objArrArray := []
	for dicSlot in dicSlotArray:
		objArrArray.append({} if dicSlot.is_empty() else {"id": String(dicSlot.item.strId), "amount": dicSlot.amount})
	return {"size": dicSlotArray.size(), "slots": objArrArray}


func from_dict(dicData: Dictionary) -> void:
	var objSavedArray: Array = dicData.get("slots", [])
	dicSlotArray.resize(int(dicData.get("size", dicSlotArray.size())))
	for intIndex in dicSlotArray.size():
		dicSlotArray[intIndex] = {}
		if intIndex >= objSavedArray.size() or objSavedArray[intIndex].is_empty():
			continue
		var resItem := ItemDatabase.get_item(StringName(objSavedArray[intIndex]["id"]))
		if resItem == null:
			push_warning("Inventory: unknown item id '%s' in save, skipped" % objSavedArray[intIndex]["id"])
			continue
		dicSlotArray[intIndex] = {"item": resItem, "amount": int(objSavedArray[intIndex]["amount"])}
	changed.emit()
