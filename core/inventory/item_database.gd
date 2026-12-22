class_name ItemDatabase
## Looks up ItemData resources by id. Scans a folder once, then caches.
##
##   var potion := ItemDatabase.get_item(&"potion")
##
## Save files store item *ids* (strings), never resources, and resolve them here
## on load. That keeps saves small and survives you editing the .tres files.
##
## Note on exported games: .tres files are converted/remapped on export, so we
## strip the ".remap" suffix when scanning. ResourceLoader.list_directory()
## handles that for you in 4.4+, which is what we use.

const ITEMS_DIR := "res://demos/inventory/items/"

static var _items: Dictionary = {}  # StringName -> ItemData


static func get_item(id: StringName) -> ItemData:
	_ensure_loaded()
	return _items.get(id)


static func get_all() -> Array[ItemData]:
	_ensure_loaded()
	var out: Array[ItemData] = []
	for item: ItemData in _items.values():
		out.append(item)
	return out


## Adds an item created at runtime (no .tres needed).
static func register(item: ItemData) -> void:
	_ensure_loaded()
	_items[item.id] = item


static func _ensure_loaded() -> void:
	if not _items.is_empty():
		return
	for file in ResourceLoader.list_directory(ITEMS_DIR):
		if not (file.ends_with(".tres") or file.ends_with(".res")):
			continue
		var res := load(ITEMS_DIR + file)
		if res is ItemData:
			var item := res as ItemData
			if _items.has(item.id):
				push_warning("Duplicate item id '%s' in %s" % [item.id, file])
			_items[item.id] = item
