extends Node2D
## 2D platformer level built in code: solid ground, one-way platforms, a
## moving platform (AnimatableBody2D + Tween), walls for wall-jumping, and
## coins (Area2D) that report through EventBus.

var _coins_label := Label.new()
var _coins := 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.16, 0.2, 0.28))
	# Ground and walls
	LevelBuilder.add_rect_2d(self, Rect2(-200, 400, 1400, 400))
	LevelBuilder.add_rect_2d(self, Rect2(1300, 400, 1200, 400))  # gap at 1200-1300
	LevelBuilder.add_rect_2d(self, Rect2(-240, -400, 40, 800))
	LevelBuilder.add_rect_2d(self, Rect2(600, 130, 40, 270))      # wall-jump pair
	LevelBuilder.add_rect_2d(self, Rect2(760, 0, 40, 330))
	# One-way platforms (jump up through them, press down... well, land on them)
	for i in 3:
		LevelBuilder.add_rect_2d(self, Rect2(150 + i * 140, 320 - i * 70, 110, 14), Color(0.55, 0.5, 0.35), true)
	LevelBuilder.add_rect_2d(self, Rect2(820, 120, 300, 20))
	_add_moving_platform(Vector2(1180, 330), Vector2(1180, 120))
	_add_moving_platform(Vector2(1500, 300), Vector2(1900, 300))

	for p in [Vector2(220, 280), Vector2(360, 210), Vector2(500, 140), Vector2(700, 60),
			Vector2(950, 80), Vector2(1250, 80), Vector2(1700, 250), Vector2(2100, 360)]:
		_add_coin(p)

	var player := PlayerPlatformer.new()
	player.position = Vector2(80, 300)
	add_child(player)

	var hud := CanvasLayer.new()
	_coins_label.position = Vector2(12, 80)
	_coins_label.add_theme_font_size_override("font_size", 22)
	hud.add_child(_coins_label)
	add_child(hud)
	_update_label()
	EventBus.item_picked_up.connect(_on_item_picked_up)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("A/D move  Space jump (tap = short, hold = high)  Jump into walls then jump again to wall-jump")


func _add_moving_platform(from: Vector2, to: Vector2) -> void:
	# AnimatableBody2D carries characters standing on it (sync_to_physics).
	var body := AnimatableBody2D.new()
	body.collision_layer = Layers.WORLD
	body.position = from
	var shape := RectangleShape2D.new()
	shape.size = Vector2(120, 16)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	body.add_child(LevelBuilder.make_rect_polygon(shape.size, Color(0.4, 0.7, 0.55)))
	add_child(body)
	var t := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(body, "position", to, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(0.5)
	t.tween_property(body, "position", from, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(0.5)


func _add_coin(pos: Vector2) -> void:
	var coin := Area2D.new()
	coin.collision_layer = Layers.PICKUP
	coin.collision_mask = Layers.PLAYER
	coin.position = pos
	var shape := CircleShape2D.new()
	shape.radius = 12
	var cs := CollisionShape2D.new()
	cs.shape = shape
	coin.add_child(cs)
	coin.add_child(LevelBuilder.make_circle_polygon(10, Color(1, 0.85, 0.2)))
	add_child(coin)
	# Little bobbing animation; tween is bound to the coin so it dies with it.
	var t := coin.create_tween().set_loops()
	t.tween_property(coin, "position:y", pos.y - 6, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(coin, "position:y", pos.y, 0.6).set_trans(Tween.TRANS_SINE)
	coin.body_entered.connect(func(body: Node2D) -> void:
		if body is PlayerPlatformer:
			EventBus.item_picked_up.emit(&"coin", 1)
			AudioManager.play_sfx(AudioManager.beep(1200.0, 0.06))
			coin.queue_free())


func _on_item_picked_up(item_id: StringName, amount: int) -> void:
	if item_id == &"coin":
		_coins += amount
		_update_label()


func _update_label() -> void:
	_coins_label.text = "Coins: %d / 8" % _coins


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))  # restore the default
