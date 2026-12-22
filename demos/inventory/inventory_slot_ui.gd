class_name InventorySlotUI
extends PanelContainer
## One cell of the inventory grid. Implements Godot's built-in drag & drop:
##   _get_drag_data()  - called on the slot you start dragging FROM
##   _can_drop_data()  - called on the slot under the mouse while dragging
##   _drop_data()      - called on the slot you release over
## The dragged "data" is any Variant; here a Dictionary describing the source.

signal use_requested(intIndex: int)

const SIZE := Vector2(64, 64)

var objInventory: Inventory
var intIndex := 0

var _nodIcon := TextureRect.new()
var _nodTile := ColorRect.new()
var _nodLetter := Label.new()
var _nodCount := Label.new()
var _resStyleNormal := StyleBoxFlat.new()
var _resStyleHover := StyleBoxFlat.new()


func _init(objInv: Inventory = null, intSlotIndex := 0) -> void:
	objInventory = objInv
	intIndex = intSlotIndex


func _ready() -> void:
	custom_minimum_size = SIZE
	_resStyleNormal.bg_color = Color(0.16, 0.17, 0.2)
	_resStyleNormal.set_border_width_all(2)
	_resStyleNormal.border_color = Color(0.3, 0.32, 0.38)
	_resStyleNormal.set_corner_radius_all(4)
	_resStyleHover = _resStyleNormal.duplicate()
	_resStyleHover.border_color = Color(0.6, 0.75, 1.0)
	add_theme_stylebox_override("panel", _resStyleNormal)
	mouse_entered.connect(func() -> void: add_theme_stylebox_override("panel", _resStyleHover))
	mouse_exited.connect(func() -> void: add_theme_stylebox_override("panel", _resStyleNormal))

	# Children ignore the mouse so the slot itself receives clicks and drags.
	for nodControl: Control in [_nodTile, _nodIcon, _nodLetter, _nodCount]:
		nodControl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nodMargin := MarginContainer.new()
	nodMargin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for strSide: String in ["left", "right", "top", "bottom"]:
		nodMargin.add_theme_constant_override("margin_" + strSide, 8)
	nodMargin.add_child(_nodTile)
	add_child(nodMargin)
	_nodIcon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_nodIcon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	nodMargin.add_child(_nodIcon)
	_nodLetter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nodLetter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nodLetter.add_theme_font_size_override("font_size", 22)
	nodMargin.add_child(_nodLetter)
	_nodCount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_nodCount.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_nodCount.add_theme_font_size_override("font_size", 14)
	_nodCount.add_theme_color_override("font_outline_color", Color.BLACK)
	_nodCount.add_theme_constant_override("outline_size", 4)
	add_child(_nodCount)
	refresh()


func refresh() -> void:
	var resItem := objInventory.get_item_at(intIndex)
	var intAmount := objInventory.get_amount_at(intIndex)
	_nodTile.visible = resItem != null and resItem.resIcon == null
	_nodLetter.visible = _nodTile.visible
	_nodIcon.texture = resItem.resIcon if resItem else null
	if resItem:
		_nodTile.color = resItem.colColor
		_nodLetter.text = resItem.strDisplayName.left(1)
		tooltip_text = resItem.get_tooltip() + "\n\nDrag to move  Right-click: use  Shift+click: split"
	else:
		tooltip_text = ""
	_nodCount.text = str(intAmount) if intAmount > 1 else ""


func _gui_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseButton and resEvent.pressed:
		var resInputEventMouseButton := resEvent as InputEventMouseButton
		if resInputEventMouseButton.button_index == MOUSE_BUTTON_RIGHT:
			use_requested.emit(intIndex)
			accept_event()
		elif resInputEventMouseButton.button_index == MOUSE_BUTTON_LEFT and resInputEventMouseButton.shift_pressed:
			objInventory.split(intIndex)
			accept_event()


func _get_drag_data(_vc2AtPosition: Vector2) -> Variant:
	if objInventory.is_slot_empty(intIndex):
		return null
	# The preview follows the mouse; it must be a fresh Control.
	var nodPreview := ColorRect.new()
	nodPreview.color = objInventory.get_item_at(intIndex).colColor
	nodPreview.size = SIZE * 0.7
	nodPreview.position = -nodPreview.size / 2.0
	var nodHolder := Control.new()  # offset wrapper so the preview is centred on the cursor
	nodHolder.add_child(nodPreview)
	nodHolder.modulate.a = 0.85
	set_drag_preview(nodHolder)
	return {"type": "inventory_slot", "inventory": objInventory, "index": intIndex}


func _can_drop_data(_vc2AtPosition: Vector2, objData: Variant) -> bool:
	return objData is Dictionary and objData.get("type") == "inventory_slot"


func _drop_data(_vc2AtPosition: Vector2, objData: Variant) -> void:
	var objFromInv: Inventory = objData["inventory"]
	var intFromIndex: int = objData["index"]
	if objFromInv == objInventory:
		objInventory.move(intFromIndex, intIndex)
	else:
		# Dropping between two different inventories (e.g. player <-> chest).
		var resItem := objFromInv.get_item_at(intFromIndex)
		var intAmount := objFromInv.get_amount_at(intFromIndex)
		var intLeftover := objInventory.add_item(resItem, intAmount)
		objFromInv.remove_at(intFromIndex, intAmount - intLeftover)
