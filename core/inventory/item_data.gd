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

@export var id: StringName = &""
@export var display_name := "New Item"
@export_multiline var description := ""
@export var type: Type = Type.MISC
@export var icon: Texture2D  ## Optional. UI falls back to a coloured tile.
@export var color := Color.GRAY  ## Tile colour when there's no icon.
@export_range(1, 999) var max_stack := 1
@export var value := 0  ## Sell price in gold.
@export_group("Consumable")
@export var heal_amount := 0.0


func is_stackable() -> bool:
	return max_stack > 1


func get_tooltip() -> String:
	var lines := [display_name, Type.keys()[type].capitalize()]
	if description != "":
		lines.append(description)
	if heal_amount > 0.0:
		lines.append("Heals %d" % heal_amount)
	lines.append("Value: %d gold" % value)
	return "\n".join(lines)
