extends Node2D
## 2D platformer level built in code: solid ground, one-way platforms, a
## moving platform (AnimatableBody2D + Tween), walls for wall-jumping, and
## coins (Area2D) that report through EventBus.

var _nodCoinsLabel := Label.new()
var _intCoins := 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.16, 0.2, 0.28))
	# Ground and walls
	LevelBuilder.add_rect_2d(self, Rect2(-200, 400, 1400, 400))
	LevelBuilder.add_rect_2d(self, Rect2(1300, 400, 1200, 400))  # gap at 1200-1300
	LevelBuilder.add_rect_2d(self, Rect2(-240, -400, 40, 800))
	LevelBuilder.add_rect_2d(self, Rect2(600, 130, 40, 270))      # wall-jump pair
	LevelBuilder.add_rect_2d(self, Rect2(760, 0, 40, 330))
	# One-way platforms (jump up through them, press down... well, land on them)
	for intIndex in 3:
		LevelBuilder.add_rect_2d(self, Rect2(150 + intIndex * 140, 320 - intIndex * 70, 110, 14), Color(0.55, 0.5, 0.35), true)
	LevelBuilder.add_rect_2d(self, Rect2(820, 120, 300, 20))
	_add_moving_platform(Vector2(1180, 330), Vector2(1180, 120))
	_add_moving_platform(Vector2(1500, 300), Vector2(1900, 300))

	for vc2CoinPos: Vector2 in [Vector2(220, 280), Vector2(360, 210), Vector2(500, 140), Vector2(700, 60),
			Vector2(950, 80), Vector2(1250, 80), Vector2(1700, 250), Vector2(2100, 360)]:
		_add_coin(vc2CoinPos)

	var nodPlayer := PlayerPlatformer.new()
	nodPlayer.position = Vector2(80, 300)
	add_child(nodPlayer)

	var nodHud := CanvasLayer.new()
	_nodCoinsLabel.position = Vector2(12, 80)
	_nodCoinsLabel.add_theme_font_size_override("font_size", 22)
	nodHud.add_child(_nodCoinsLabel)
	add_child(nodHud)
	_update_label()
	EventBus.item_picked_up.connect(_on_item_picked_up)
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("A/D move  Space jump (tap = short, hold = high)  Jump into walls then jump again to wall-jump")


func _add_moving_platform(vc2From: Vector2, vc2To: Vector2) -> void:
	# AnimatableBody2D carries characters standing on it (sync_to_physics).
	var nodBody := AnimatableBody2D.new()
	nodBody.collision_layer = Layers.WORLD
	nodBody.position = vc2From
	var resShape := RectangleShape2D.new()
	resShape.size = Vector2(120, 16)
	var nodCollisionShape2D := CollisionShape2D.new()
	nodCollisionShape2D.shape = resShape
	nodBody.add_child(nodCollisionShape2D)
	nodBody.add_child(LevelBuilder.make_rect_polygon(resShape.size, Color(0.4, 0.7, 0.55)))
	add_child(nodBody)
	var objTween := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	objTween.tween_property(nodBody, "position", vc2To, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	objTween.tween_interval(0.5)
	objTween.tween_property(nodBody, "position", vc2From, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	objTween.tween_interval(0.5)


func _add_coin(vc2Pos: Vector2) -> void:
	var nodCoin := Area2D.new()
	nodCoin.collision_layer = Layers.PICKUP
	nodCoin.collision_mask = Layers.PLAYER
	nodCoin.position = vc2Pos
	var resShape := CircleShape2D.new()
	resShape.radius = 12
	var nodCollisionShape2D := CollisionShape2D.new()
	nodCollisionShape2D.shape = resShape
	nodCoin.add_child(nodCollisionShape2D)
	nodCoin.add_child(LevelBuilder.make_circle_polygon(10, Color(1, 0.85, 0.2)))
	add_child(nodCoin)
	# Little bobbing animation; tween is bound to the coin so it dies with it.
	var objTween := nodCoin.create_tween().set_loops()
	objTween.tween_property(nodCoin, "position:y", vc2Pos.y - 6, 0.6).set_trans(Tween.TRANS_SINE)
	objTween.tween_property(nodCoin, "position:y", vc2Pos.y, 0.6).set_trans(Tween.TRANS_SINE)
	nodCoin.body_entered.connect(func(nodBody: Node2D) -> void:
		if nodBody is PlayerPlatformer:
			EventBus.item_picked_up.emit(&"coin", 1)
			AudioManager.play_sfx(AudioManager.beep(1200.0, 0.06))
			nodCoin.queue_free())


func _on_item_picked_up(strItemId: StringName, intAmount: int) -> void:
	if strItemId == &"coin":
		_intCoins += intAmount
		_update_label()


func _update_label() -> void:
	_nodCoinsLabel.text = "Coins: %d / 8" % _intCoins


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))  # restore the default
