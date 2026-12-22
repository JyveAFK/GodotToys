extends Node2D
## Save/load demo.
##   * Edit the name/gold, drag the tokens (right-click recolours them).
##   * Save to slot 1-3, change things, then load - everything comes back.
##   * Toggle encryption to write .sav instead of .json.
##   * "Resource save" shows the ResourceSaver alternative (and its caveat).
## The JSON panel shows exactly what's on disk.

const RESOURCE_SAVE_PATH := "user://saves/resource_save.tres"

var _nodNameEdit := LineEdit.new()
var _nodGoldSpin := SpinBox.new()
var _nodSlotList := ItemList.new()
var _nodRaw := TextEdit.new()
var _nodStatus := Label.new()
var _nodEncrypt := CheckBox.new()
var _nodTokenArray: Array[DraggableToken] = []


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.13, 0.14, 0.17))
	var colColorArray := [Color.CORNFLOWER_BLUE, Color.SALMON, Color.MEDIUM_SEA_GREEN]
	for intIndex in 3:
		var nodDraggableToken := DraggableToken.new()
		nodDraggableToken.name = "Token%d" % intIndex  # node path = save key, so give stable names
		nodDraggableToken.colColor = colColorArray[intIndex]
		nodDraggableToken.position = Vector2(160 + intIndex * 90, 560)
		add_child(nodDraggableToken)
		_nodTokenArray.append(nodDraggableToken)

	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodPanel := VBoxContainer.new()
	nodPanel.position = Vector2(30, 80)
	nodPanel.custom_minimum_size.x = 380
	nodPanel.add_theme_constant_override("separation", 8)
	nodUi.add_child(nodPanel)

	var nodForm := GridContainer.new()
	nodForm.columns = 2
	nodPanel.add_child(nodForm)
	nodForm.add_child(_make_label("Player name"))
	_nodNameEdit.text = GameState.strPlayerName
	_nodNameEdit.custom_minimum_size.x = 220
	_nodNameEdit.text_changed.connect(func(strText: String) -> void: GameState.strPlayerName = strText)
	nodForm.add_child(_nodNameEdit)
	nodForm.add_child(_make_label("Gold"))
	_nodGoldSpin.max_value = 99999
	_nodGoldSpin.value = GameState.intGold
	_nodGoldSpin.value_changed.connect(func(fltValue: float) -> void: GameState.intGold = int(fltValue))
	nodForm.add_child(_nodGoldSpin)

	nodPanel.add_child(_make_label("Save slots"))
	_nodSlotList.custom_minimum_size = Vector2(380, 100)
	_nodSlotList.item_selected.connect(func(_intIndex: int) -> void: _show_raw())
	nodPanel.add_child(_nodSlotList)
	var nodButtons := HBoxContainer.new()
	nodPanel.add_child(nodButtons)
	_add_button(nodButtons, "Save", _on_save)
	_add_button(nodButtons, "Load", _on_load)
	_add_button(nodButtons, "Delete", _on_delete)
	_nodEncrypt.text = "Encrypt"
	_nodEncrypt.toggled.connect(func(bolOn: bool) -> void: SaveManager.bolEncrypt = bolOn)
	nodButtons.add_child(_nodEncrypt)
	var nodResRow := HBoxContainer.new()
	nodPanel.add_child(nodResRow)
	_add_button(nodResRow, "Resource save (.tres)", _on_resource_save)
	_add_button(nodResRow, "Resource load", _on_resource_load)
	_add_button(nodResRow, "Open save folder", func() -> void:
		OS.shell_open(ProjectSettings.globalize_path("user://saves")))
	_nodStatus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nodStatus.custom_minimum_size.x = 380
	nodPanel.add_child(_nodStatus)
	nodPanel.add_child(_make_label("Drag the circles below (right-click recolours)."))

	_nodRaw.position = Vector2(450, 80)
	_nodRaw.size = Vector2(780, 600)
	_nodRaw.editable = false
	_nodRaw.add_theme_font_size_override("font_size", 13)
	nodUi.add_child(_nodRaw)

	SaveManager.save_completed.connect(func(intSlot: int, bolOk: bool) -> void: _set_status("Saved slot %d: %s" % [intSlot, "ok" if bolOk else "FAILED"]))
	_refresh_slots()
	_nodSlotList.select(0)
	_show_raw()
	DemoOverlay.set_help("Change name/gold, drag tokens, save. Then change things and load. user:// path: %s" % ProjectSettings.globalize_path("user://"))


func _selected_slot() -> int:
	var intSelArray := _nodSlotList.get_selected_items()
	return (intSelArray[0] + 1) if not intSelArray.is_empty() else 1


func _refresh_slots() -> void:
	var intKeep := _selected_slot() - 1
	_nodSlotList.clear()
	for intSlot in range(1, 4):
		var dicInfo := SaveManager.get_slot_info(intSlot) if SaveManager.slot_exists(intSlot) else {}
		if dicInfo.is_empty():
			_nodSlotList.add_item("Slot %d - empty" % intSlot)
		else:
			var intMins := int(dicInfo.get("play_time", 0.0)) / 60
			_nodSlotList.add_item("Slot %d - %s - %s - %dm played" % [intSlot, dicInfo.get("player_name", "?"), dicInfo.get("datetime", "?"), intMins])
	_nodSlotList.select(intKeep)


func _on_save() -> void:
	SaveManager.save_game(_selected_slot())
	_refresh_slots()
	_show_raw()


func _on_load() -> void:
	var intErr := SaveManager.load_game(_selected_slot())
	_set_status("Load slot %d: %s" % [_selected_slot(), error_string(intErr)])
	_nodNameEdit.text = GameState.strPlayerName
	_nodGoldSpin.set_value_no_signal(GameState.intGold)


func _on_delete() -> void:
	SaveManager.delete_slot(_selected_slot())
	_set_status("Deleted slot %d" % _selected_slot())
	_refresh_slots()
	_show_raw()


func _show_raw() -> void:
	_nodRaw.text = SaveManager.get_raw_text(_selected_slot())


func _on_resource_save() -> void:
	var resRes := SaveGameResource.new()
	resRes.strPlayerName = GameState.strPlayerName
	resRes.intGold = GameState.intGold
	resRes.fltPlayTime = GameState.fltPlayTime
	resRes.strSavedAt = Time.get_datetime_string_from_system()
	for nodDraggableToken in _nodTokenArray:
		resRes.vc2TokenPositionArray.append(nodDraggableToken.position)
		resRes.colTokenColorArray.append(nodDraggableToken.colColor)
	var intErr := ResourceSaver.save(resRes, RESOURCE_SAVE_PATH)
	_set_status("ResourceSaver.save: %s" % error_string(intErr))
	_nodRaw.text = FileAccess.get_file_as_string(RESOURCE_SAVE_PATH)


func _on_resource_load() -> void:
	if not ResourceLoader.exists(RESOURCE_SAVE_PATH):
		_set_status("No resource save yet")
		return
	# CACHE_MODE_IGNORE: otherwise you'd get the cached copy from the last load.
	var resRes := ResourceLoader.load(RESOURCE_SAVE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGameResource
	if resRes == null:
		_set_status("Not a SaveGameResource")
		return
	GameState.strPlayerName = resRes.strPlayerName
	GameState.intGold = resRes.intGold
	_nodNameEdit.text = resRes.strPlayerName
	_nodGoldSpin.set_value_no_signal(resRes.intGold)
	for intIndex in mini(_nodTokenArray.size(), resRes.vc2TokenPositionArray.size()):
		_nodTokenArray[intIndex].position = resRes.vc2TokenPositionArray[intIndex]
		_nodTokenArray[intIndex].colColor = resRes.colTokenColorArray[intIndex]
		_nodTokenArray[intIndex].queue_redraw()
	_set_status("Loaded resource save from %s" % resRes.strSavedAt)


func _set_status(strText: String) -> void:
	_nodStatus.text = strText


func _make_label(strText: String) -> Label:
	var nodLabel := Label.new()
	nodLabel.text = strText
	return nodLabel


func _add_button(nodParent: Node, strText: String, objCallable: Callable) -> void:
	var nodButton := Button.new()
	nodButton.text = strText
	nodButton.pressed.connect(objCallable)
	nodParent.add_child(nodButton)


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))
