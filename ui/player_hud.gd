class_name PlayerHUD
extends CanvasLayer
## Minimal first-person HUD built in code: crosshair, interaction prompt,
## optional health bar and a centre "toast" message.
##
##   var nodHud := PlayerHUD.new()
##   add_child(nodHud)
##   nodHud.connect_player(nodPlayer)          # prompt follows player's target
##   nodHud.connect_health(nodHealth)
##   nodHud.toast("Picked up a key")

var nodPrompt := Label.new()
var nodCrosshair := Control.new()
var nodHealthBar := ProgressBar.new()
var _nodToast := Label.new()
var _objToastTween: Tween


func _ready() -> void:
	layer = 10
	nodCrosshair.set_anchors_preset(Control.PRESET_CENTER)
	nodCrosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodCrosshair.draw.connect(_draw_crosshair)
	add_child(nodCrosshair)

	nodPrompt.set_anchors_preset(Control.PRESET_CENTER)
	nodPrompt.position = Vector2(-200, 30)
	nodPrompt.custom_minimum_size = Vector2(400, 0)
	nodPrompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nodPrompt.add_theme_font_size_override("font_size", 20)
	nodPrompt.add_theme_color_override("font_outline_color", Color.BLACK)
	nodPrompt.add_theme_constant_override("outline_size", 5)
	add_child(nodPrompt)

	nodHealthBar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	nodHealthBar.position = Vector2(20, -44)
	nodHealthBar.custom_minimum_size = Vector2(260, 24)
	nodHealthBar.show_percentage = false
	nodHealthBar.visible = false
	var resFill := StyleBoxFlat.new()
	resFill.bg_color = Color(0.8, 0.2, 0.2)
	nodHealthBar.add_theme_stylebox_override("fill", resFill)
	add_child(nodHealthBar)

	_nodToast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_nodToast.position = Vector2(-300, 90)
	_nodToast.custom_minimum_size = Vector2(600, 0)
	_nodToast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nodToast.add_theme_font_size_override("font_size", 24)
	_nodToast.add_theme_color_override("font_outline_color", Color.BLACK)
	_nodToast.add_theme_constant_override("outline_size", 6)
	_nodToast.modulate.a = 0.0
	add_child(_nodToast)


func _draw_crosshair() -> void:
	var colLine := Color(1, 1, 1, 0.85)
	nodCrosshair.draw_line(Vector2(-8, 0), Vector2(-3, 0), colLine, 2.0)
	nodCrosshair.draw_line(Vector2(3, 0), Vector2(8, 0), colLine, 2.0)
	nodCrosshair.draw_line(Vector2(0, -8), Vector2(0, -3), colLine, 2.0)
	nodCrosshair.draw_line(Vector2(0, 3), Vector2(0, 8), colLine, 2.0)


func connect_player(nodPlayer: Node) -> void:
	if nodPlayer.has_signal(&"interaction_prompt_changed"):
		nodPlayer.interaction_prompt_changed.connect(func(strText: String) -> void: nodPrompt.text = strText)


func connect_health(nodHealth: HealthComponent) -> void:
	nodHealthBar.visible = true
	nodHealthBar.max_value = nodHealth.fltMaxHealth
	nodHealthBar.value = nodHealth.fltCurrentHealth
	nodHealth.health_changed.connect(func(fltCurrent: float, fltMaximum: float) -> void:
		nodHealthBar.max_value = fltMaximum
		# Animate the bar instead of snapping.
		create_tween().tween_property(nodHealthBar, "value", fltCurrent, 0.2))


func toast(strText: String, fltDuration := 2.0) -> void:
	_nodToast.text = strText
	if _objToastTween:
		_objToastTween.kill()
	_objToastTween = create_tween()
	_objToastTween.tween_property(_nodToast, "modulate:a", 1.0, 0.15)
	_objToastTween.tween_interval(fltDuration)
	_objToastTween.tween_property(_nodToast, "modulate:a", 0.0, 0.4)
