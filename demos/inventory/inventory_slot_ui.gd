class_name InventorySlotUI
extends PanelContainer
## One cell of the inventory grid. Implements Godot's built-in drag & drop:
##   _get_drag_data()  - called on the slot you start dragging FROM
##   _can_drop_data()  - called on the slot under the mouse while dragging
##   _drop_data()      - called on the slot you release over
## The dragged "data" is any Variant; here a Dictionary describing the source.

signal use_requested(index: int)

const SIZE := Vector2(64, 64)

var inventory: Inventory
var index := 0

var _icon := TextureRect.new()
var _tile := ColorRect.new()
var _letter := Label.new()
var _count := Label.new()
var _style_normal := StyleBoxFlat.new()
var _style_hover := StyleBoxFlat.new()


func _init(inv: Inventory = null, slot_index := 0) -> void:
	inventory = inv
	index = slot_index


func _ready() -> void:
	custom_minimum_size = SIZE
	_style_normal.bg_color = Color(0.16, 0.17, 0.2)
	_style_normal.set_border_width_all(2)
	_style_normal.border_color = Color(0.3, 0.32, 0.38)
	_style_normal.set_corner_radius_all(4)
	_style_hover = _style_normal.duplicate()
	_style_hover.border_color = Color(0.6, 0.75, 1.0)
	add_theme_stylebox_override("panel", _style_normal)
	mouse_entered.connect(func() -> void: add_theme_stylebox_override("panel", _style_hover))
	mouse_exited.connect(func() -> void: add_theme_stylebox_override("panel", _style_normal))

	# Children ignore the mouse so the slot itself receives clicks and drags.
	for c: Control in [_tile, _icon, _letter, _count]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_child(_tile)
	add_child(margin)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	margin.add_child(_icon)
	_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter.add_theme_font_size_override("font_size", 22)
	margin.add_child(_letter)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count.add_theme_font_size_override("font_size", 14)
	_count.add_theme_color_override("font_outline_color", Color.BLACK)
	_count.add_theme_constant_override("outline_size", 4)
	add_child(_count)
	refresh()


func refresh() -> void:
	var item := inventory.get_item_at(index)
	var amount := inventory.get_amount_at(index)
	_tile.visible = item != null and item.icon == null
	_letter.visible = _tile.visible
	_icon.texture = item.icon if item else null
	if item:
		_tile.color = item.color
		_letter.text = item.display_name.left(1)
		tooltip_text = item.get_tooltip() + "\n\nDrag to move  Right-click: use  Shift+click: split"
	else:
		tooltip_text = ""
	_count.text = str(amount) if amount > 1 else ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			use_requested.emit(index)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed:
			inventory.split(index)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if inventory.is_slot_empty(index):
		return null
	# The preview follows the mouse; it must be a fresh Control.
	var preview := ColorRect.new()
	preview.color = inventory.get_item_at(index).color
	preview.size = SIZE * 0.7
	preview.position = -preview.size / 2.0
	var holder := Control.new()  # offset wrapper so the preview is centred on the cursor
	holder.add_child(preview)
	holder.modulate.a = 0.85
	set_drag_preview(holder)
	return {"type": "inventory_slot", "inventory": inventory, "index": index}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type") == "inventory_slot"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var from_inv: Inventory = data["inventory"]
	var from_index: int = data["index"]
	if from_inv == inventory:
		inventory.move(from_index, index)
	else:
		# Dropping between two different inventories (e.g. player <-> chest).
		var item := from_inv.get_item_at(from_index)
		var amount := from_inv.get_amount_at(from_index)
		var leftover := inventory.add_item(item, amount)
		from_inv.remove_at(from_index, amount - leftover)
