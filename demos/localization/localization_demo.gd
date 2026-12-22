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

var _locales := ["en", "fr", "es", "de"]
var _dynamic := Label.new()
var _apples := 1
var _apple_label := Label.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.13, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := VBoxContainer.new()
	v.position = Vector2(40, 90)
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var title := Label.new()
	title.text = "TITLE"  # a translation key: translated automatically
	title.add_theme_font_size_override("font_size", 30)
	v.add_child(title)
	var greet := Label.new()
	greet.text = "GREETING"
	v.add_child(greet)
	v.add_child(_dynamic)
	for key in ["BUTTON_START", "BUTTON_OPTIONS", "BUTTON_QUIT"]:
		var b := Button.new()
		b.text = key
		b.custom_minimum_size.x = 260
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
	var row := HBoxContainer.new()
	v.add_child(row)
	var add := Button.new()
	add.text = "ADD_APPLE"
	add.pressed.connect(func() -> void:
		_apples += 1
		_update_dynamic())
	row.add_child(add)
	row.add_child(_apple_label)

	var lang_row := HBoxContainer.new()
	v.add_child(lang_row)
	var lang_label := Label.new()
	lang_label.text = "LANGUAGE"
	lang_row.add_child(lang_label)
	var picker := OptionButton.new()
	for loc: String in _locales:
		# TranslationServer knows the display name of every locale code.
		picker.add_item(TranslationServer.get_locale_name(loc))
	picker.item_selected.connect(func(i: int) -> void:
		TranslationServer.set_locale(_locales[i])
		_update_dynamic())
	lang_row.add_child(picker)
	picker.select(maxi(_locales.find(TranslationServer.get_locale().left(2)), 0))
	_update_dynamic()
	DemoOverlay.set_help("Pick a language. Static labels update themselves; code-built strings use tr().")


## Text assembled in code must be re-translated when the locale changes.
func _update_dynamic() -> void:
	_dynamic.text = tr("WELCOME_NAME").format({"name": GameState.player_name}) + "  " + tr("GOLD_COUNT") % GameState.gold
	_apple_label.text = "%d %s" % [_apples, tr("ITEM_APPLE") if _apples == 1 else tr("ITEM_APPLES")]


## Controls get NOTIFICATION_TRANSLATION_CHANGED when the locale changes -
## the other way to refresh code-built text.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_dynamic()
