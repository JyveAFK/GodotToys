class_name PlayerHUD
extends CanvasLayer
## Minimal first-person HUD built in code: crosshair, interaction prompt,
## optional health bar and a centre "toast" message.
##
##   var hud := PlayerHUD.new()
##   add_child(hud)
##   hud.connect_player(player)          # prompt follows player's target
##   hud.connect_health(health_component)
##   hud.toast("Picked up a key")

var prompt := Label.new()
var crosshair := Control.new()
var health_bar := ProgressBar.new()
var _toast := Label.new()
var _toast_tween: Tween


func _ready() -> void:
	layer = 10
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_crosshair)
	add_child(crosshair)

	prompt.set_anchors_preset(Control.PRESET_CENTER)
	prompt.position = Vector2(-200, 30)
	prompt.custom_minimum_size = Vector2(400, 0)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 5)
	add_child(prompt)

	health_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	health_bar.position = Vector2(20, -44)
	health_bar.custom_minimum_size = Vector2(260, 24)
	health_bar.show_percentage = false
	health_bar.visible = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.8, 0.2, 0.2)
	health_bar.add_theme_stylebox_override("fill", fill)
	add_child(health_bar)

	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-300, 90)
	_toast.custom_minimum_size = Vector2(600, 0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 24)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.modulate.a = 0.0
	add_child(_toast)


func _draw_crosshair() -> void:
	var c := Color(1, 1, 1, 0.85)
	crosshair.draw_line(Vector2(-8, 0), Vector2(-3, 0), c, 2.0)
	crosshair.draw_line(Vector2(3, 0), Vector2(8, 0), c, 2.0)
	crosshair.draw_line(Vector2(0, -8), Vector2(0, -3), c, 2.0)
	crosshair.draw_line(Vector2(0, 3), Vector2(0, 8), c, 2.0)


func connect_player(player: Node) -> void:
	if player.has_signal(&"interaction_prompt_changed"):
		player.interaction_prompt_changed.connect(func(text: String) -> void: prompt.text = text)


func connect_health(health: HealthComponent) -> void:
	health_bar.visible = true
	health_bar.max_value = health.max_health
	health_bar.value = health.current_health
	health.health_changed.connect(func(current: float, maximum: float) -> void:
		health_bar.max_value = maximum
		# Animate the bar instead of snapping.
		create_tween().tween_property(health_bar, "value", current, 0.2))


func toast(text: String, duration := 2.0) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
