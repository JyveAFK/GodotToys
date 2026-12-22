extends Node2D
## Save/load demo.
##   * Edit the name/gold, drag the tokens (right-click recolours them).
##   * Save to slot 1-3, change things, then load - everything comes back.
##   * Toggle encryption to write .sav instead of .json.
##   * "Resource save" shows the ResourceSaver alternative (and its caveat).
## The JSON panel shows exactly what's on disk.

const RESOURCE_SAVE_PATH := "user://saves/resource_save.tres"

var _name_edit := LineEdit.new()
var _gold_spin := SpinBox.new()
var _slot_list := ItemList.new()
var _raw := TextEdit.new()
var _status := Label.new()
var _encrypt := CheckBox.new()
var _tokens: Array[DraggableToken] = []


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.13, 0.14, 0.17))
	var colors := [Color.CORNFLOWER_BLUE, Color.SALMON, Color.MEDIUM_SEA_GREEN]
	for i in 3:
		var t := DraggableToken.new()
		t.name = "Token%d" % i  # node path = save key, so give stable names
		t.color = colors[i]
		t.position = Vector2(160 + i * 90, 560)
		add_child(t)
		_tokens.append(t)

	var ui := CanvasLayer.new()
	add_child(ui)
	var panel := VBoxContainer.new()
	panel.position = Vector2(30, 80)
	panel.custom_minimum_size.x = 380
	panel.add_theme_constant_override("separation", 8)
	ui.add_child(panel)

	var form := GridContainer.new()
	form.columns = 2
	panel.add_child(form)
	form.add_child(_make_label("Player name"))
	_name_edit.text = GameState.player_name
	_name_edit.custom_minimum_size.x = 220
	_name_edit.text_changed.connect(func(t: String) -> void: GameState.player_name = t)
	form.add_child(_name_edit)
	form.add_child(_make_label("Gold"))
	_gold_spin.max_value = 99999
	_gold_spin.value = GameState.gold
	_gold_spin.value_changed.connect(func(v: float) -> void: GameState.gold = int(v))
	form.add_child(_gold_spin)

	panel.add_child(_make_label("Save slots"))
	_slot_list.custom_minimum_size = Vector2(380, 100)
	_slot_list.item_selected.connect(func(_i: int) -> void: _show_raw())
	panel.add_child(_slot_list)
	var buttons := HBoxContainer.new()
	panel.add_child(buttons)
	_add_button(buttons, "Save", _on_save)
	_add_button(buttons, "Load", _on_load)
	_add_button(buttons, "Delete", _on_delete)
	_encrypt.text = "Encrypt"
	_encrypt.toggled.connect(func(on: bool) -> void: SaveManager.encrypt = on)
	buttons.add_child(_encrypt)
	var res_row := HBoxContainer.new()
	panel.add_child(res_row)
	_add_button(res_row, "Resource save (.tres)", _on_resource_save)
	_add_button(res_row, "Resource load", _on_resource_load)
	_add_button(res_row, "Open save folder", func() -> void:
		OS.shell_open(ProjectSettings.globalize_path("user://saves")))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 380
	panel.add_child(_status)
	panel.add_child(_make_label("Drag the circles below (right-click recolours)."))

	_raw.position = Vector2(450, 80)
	_raw.size = Vector2(780, 600)
	_raw.editable = false
	_raw.add_theme_font_size_override("font_size", 13)
	ui.add_child(_raw)

	SaveManager.save_completed.connect(func(slot: int, ok: bool) -> void: _set_status("Saved slot %d: %s" % [slot, "ok" if ok else "FAILED"]))
	_refresh_slots()
	_slot_list.select(0)
	_show_raw()
	DemoOverlay.set_help("Change name/gold, drag tokens, save. Then change things and load. user:// path: %s" % ProjectSettings.globalize_path("user://"))


func _selected_slot() -> int:
	var sel := _slot_list.get_selected_items()
	return (sel[0] + 1) if not sel.is_empty() else 1


func _refresh_slots() -> void:
	var keep := _selected_slot() - 1
	_slot_list.clear()
	for slot in range(1, 4):
		var info := SaveManager.get_slot_info(slot) if SaveManager.slot_exists(slot) else {}
		if info.is_empty():
			_slot_list.add_item("Slot %d - empty" % slot)
		else:
			var mins := int(info.get("play_time", 0.0)) / 60
			_slot_list.add_item("Slot %d - %s - %s - %dm played" % [slot, info.get("player_name", "?"), info.get("datetime", "?"), mins])
	_slot_list.select(keep)


func _on_save() -> void:
	SaveManager.save_game(_selected_slot())
	_refresh_slots()
	_show_raw()


func _on_load() -> void:
	var err := SaveManager.load_game(_selected_slot())
	_set_status("Load slot %d: %s" % [_selected_slot(), error_string(err)])
	_name_edit.text = GameState.player_name
	_gold_spin.set_value_no_signal(GameState.gold)


func _on_delete() -> void:
	SaveManager.delete_slot(_selected_slot())
	_set_status("Deleted slot %d" % _selected_slot())
	_refresh_slots()
	_show_raw()


func _show_raw() -> void:
	_raw.text = SaveManager.get_raw_text(_selected_slot())


func _on_resource_save() -> void:
	var res := SaveGameResource.new()
	res.player_name = GameState.player_name
	res.gold = GameState.gold
	res.play_time = GameState.play_time
	res.saved_at = Time.get_datetime_string_from_system()
	for t in _tokens:
		res.token_positions.append(t.position)
		res.token_colors.append(t.color)
	var err := ResourceSaver.save(res, RESOURCE_SAVE_PATH)
	_set_status("ResourceSaver.save: %s" % error_string(err))
	_raw.text = FileAccess.get_file_as_string(RESOURCE_SAVE_PATH)


func _on_resource_load() -> void:
	if not ResourceLoader.exists(RESOURCE_SAVE_PATH):
		_set_status("No resource save yet")
		return
	# CACHE_MODE_IGNORE: otherwise you'd get the cached copy from the last load.
	var res := ResourceLoader.load(RESOURCE_SAVE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGameResource
	if res == null:
		_set_status("Not a SaveGameResource")
		return
	GameState.player_name = res.player_name
	GameState.gold = res.gold
	_name_edit.text = res.player_name
	_gold_spin.set_value_no_signal(res.gold)
	for i in mini(_tokens.size(), res.token_positions.size()):
		_tokens[i].position = res.token_positions[i]
		_tokens[i].color = res.token_colors[i]
		_tokens[i].queue_redraw()
	_set_status("Loaded resource save from %s" % res.saved_at)


func _set_status(text: String) -> void:
	_status.text = text


func _make_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _add_button(parent: Node, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))
