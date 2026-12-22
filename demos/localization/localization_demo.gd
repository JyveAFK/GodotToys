extends Control
## Localization demo.
##
## Setup (already done in this project):
##   1. translations.csv - first column "keys", one column per locale.
##   2. Godot imports it into translations.<locale>.translation files.
##   3. Project Settings > Localization > Translations lists those files
##      (see [internationalization] in project.godot).
##
## Then:
##   * Any Label/Button whose text IS a key translates itself automatically
##     (auto_translate_mode, on by default) and updates on locale change.
##   * In code use tr("KEY"), with .format() or % for placeholders.
##   * TranslationServer.set_locale("fr") switches language live.
##   * Plurals: CSV can't express them; use separate keys (below) or .po files
##     with tr_n(), which know each language's plural rules.

var _strLocaleArray := ["en", "fr", "es", "de"]
var _nodDynamic := Label.new()
var _intApples := 1
var _nodAppleLabel := Label.new()


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.12, 0.13, 0.16)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)
	var nodVBoxContainer := VBoxContainer.new()
	nodVBoxContainer.position = Vector2(40, 90)
	nodVBoxContainer.add_theme_constant_override("separation", 10)
	add_child(nodVBoxContainer)

	var nodTitle := Label.new()
	nodTitle.text = "TITLE"  # a translation key: translated automatically
	nodTitle.add_theme_font_size_override("font_size", 30)
	nodVBoxContainer.add_child(nodTitle)
	var nodGreet := Label.new()
	nodGreet.text = "GREETING"
	nodVBoxContainer.add_child(nodGreet)
	nodVBoxContainer.add_child(_nodDynamic)
	for strKey: String in ["BUTTON_START", "BUTTON_OPTIONS", "BUTTON_QUIT"]:
		var nodButton := Button.new()
		nodButton.text = strKey
		nodButton.custom_minimum_size.x = 260
		nodButton.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		nodVBoxContainer.add_child(nodButton)
	var nodRow := HBoxContainer.new()
	nodVBoxContainer.add_child(nodRow)
	var nodAdd := Button.new()
	nodAdd.text = "ADD_APPLE"
	nodAdd.pressed.connect(func() -> void:
		_intApples += 1
		_update_dynamic())
	nodRow.add_child(nodAdd)
	nodRow.add_child(_nodAppleLabel)

	var nodLangRow := HBoxContainer.new()
	nodVBoxContainer.add_child(nodLangRow)
	var nodLangLabel := Label.new()
	nodLangLabel.text = "LANGUAGE"
	nodLangRow.add_child(nodLangLabel)
	var nodPicker := OptionButton.new()
	for strLoc: String in _strLocaleArray:
		# TranslationServer knows the display name of every locale code.
		nodPicker.add_item(TranslationServer.get_locale_name(strLoc))
	nodPicker.item_selected.connect(func(intIndex: int) -> void:
		TranslationServer.set_locale(_strLocaleArray[intIndex])
		_update_dynamic())
	nodLangRow.add_child(nodPicker)
	nodPicker.select(maxi(_strLocaleArray.find(TranslationServer.get_locale().left(2)), 0))
	_update_dynamic()
	DemoOverlay.set_help("Pick a language. Static labels update themselves; code-built strings use tr().")


## Text assembled in code must be re-translated when the locale changes.
func _update_dynamic() -> void:
	_nodDynamic.text = tr("WELCOME_NAME").format({"name": GameState.strPlayerName}) + "  " + tr("GOLD_COUNT") % GameState.intGold
	_nodAppleLabel.text = "%d %s" % [_intApples, tr("ITEM_APPLE") if _intApples == 1 else tr("ITEM_APPLES")]


## Controls get NOTIFICATION_TRANSLATION_CHANGED when the locale changes -
## the other way to refresh code-built text.
func _notification(intWhat: int) -> void:
	if intWhat == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_dynamic()
