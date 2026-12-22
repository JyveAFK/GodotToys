@tool
class_name ItemData
extends Resource
## Definition of an item type (a "template"), saved as a .tres file.
##
## This is the custom Resource pattern: data lives in files you can edit in the
## Inspector, and many objects share one instance. The inventory stores a
## *reference* to an ItemData plus a count - never a copy.
##
## Create new items in the editor: FileSystem > right-click > New > Resource >
## ItemData. See res://demos/inventory/items/ for examples.

enum Type { MISC, WEAPON, CONSUMABLE, MATERIAL, CURRENCY }

@export var strId: StringName = &""
@export var strDisplayName := "New Item"
@export_multiline var strDescription := ""
@export var intType: Type = Type.MISC
@export var resIcon: Texture2D  ## Optional. UI falls back to a coloured tile.
@export var colColor := Color.GRAY  ## Tile colour when there's no icon.
@export_range(1, 999) var intMaxStack := 1
@export var intValue := 0  ## Sell price in gold.
@export_group("Consumable")
@export var fltHealAmount := 0.0


func is_stackable() -> bool:
	return intMaxStack > 1


func get_tooltip() -> String:
	var objLineArray := [strDisplayName, Type.keys()[intType].capitalize()]
	if strDescription != "":
		objLineArray.append(strDescription)
	if fltHealAmount > 0.0:
		objLineArray.append("Heals %d" % fltHealAmount)
	objLineArray.append("Value: %d gold" % intValue)
	return "\n".join(objLineArray)
