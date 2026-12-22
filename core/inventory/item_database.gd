class_name ItemDatabase
## Looks up ItemData resources by id. Scans a folder once, then caches.
##
##   var resPotion := ItemDatabase.get_item(&"potion")
##
## Save files store item *ids* (strings), never resources, and resolve them here
## on load. That keeps saves small and survives you editing the .tres files.
##
## Note on exported games: .tres files are converted/remapped on export, so a
## plain DirAccess listing would only show ".remap" files. We don't strip
## anything ourselves: ResourceLoader.list_directory() (4.4+) returns the original
## file names as seen in the editor, which is why it's used here.

const ITEMS_DIR := "res://demos/inventory/items/"

static var _dicItems: Dictionary = {}  # StringName -> ItemData


static func get_item(strId: StringName) -> ItemData:
	_ensure_loaded()
	return _dicItems.get(strId)


static func get_all() -> Array[ItemData]:
	_ensure_loaded()
	var resOutArray: Array[ItemData] = []
	for resItem: ItemData in _dicItems.values():
		resOutArray.append(resItem)
	return resOutArray


## Adds an item created at runtime (no .tres needed).
static func register(resItem: ItemData) -> void:
	_ensure_loaded()
	_dicItems[resItem.strId] = resItem


static func _ensure_loaded() -> void:
	if not _dicItems.is_empty():
		return
	for strFile in ResourceLoader.list_directory(ITEMS_DIR):
		if not (strFile.ends_with(".tres") or strFile.ends_with(".res")):
			continue
		var resRes := load(ITEMS_DIR + strFile)
		if resRes is ItemData:
			var resItem := resRes as ItemData
			if _dicItems.has(resItem.strId):
				push_warning("Duplicate item id '%s' in %s" % [resItem.strId, strFile])
			_dicItems[resItem.strId] = resItem
