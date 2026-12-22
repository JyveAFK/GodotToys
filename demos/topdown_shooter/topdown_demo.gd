extends Node2D
## Top-down arena with enemy waves. Shows wiring the pieces together:
## ObjectPool for bullets, a Timer-driven spawner, HUD bound to signals,
## and a game-over/restart flow.

var player: PlayerTopDown
var _wave := 0
var _alive := 0
var _score := 0
var _hud_label := Label.new()
var _health_bar := ProgressBar.new()
var _pool := ObjectPool.new()
var _arena := Rect2(-640, -400, 1280, 800)


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.13, 0.12))
	var floor_poly := LevelBuilder.make_rect_polygon(_arena.size, Color(0.18, 0.2, 0.18))
	floor_poly.position = _arena.get_center()
	add_child(floor_poly)
	var t := 30.0
	LevelBuilder.add_rect_2d(self, Rect2(_arena.position.x - t, _arena.position.y - t, _arena.size.x + t * 2, t))
	LevelBuilder.add_rect_2d(self, Rect2(_arena.position.x - t, _arena.end.y, _arena.size.x + t * 2, t))
	LevelBuilder.add_rect_2d(self, Rect2(_arena.position.x - t, _arena.position.y, t, _arena.size.y))
	LevelBuilder.add_rect_2d(self, Rect2(_arena.end.x, _arena.position.y, t, _arena.size.y))
	for r in [Rect2(-300, -150, 80, 80), Rect2(220, 120, 80, 80), Rect2(-60, 200, 120, 30), Rect2(150, -250, 30, 140)]:
		LevelBuilder.add_rect_2d(self, r, Color(0.3, 0.33, 0.3))

	_pool.scene = preload("res://demos/topdown_shooter/bullet.tscn")
	_pool.initial_size = 40
	_pool.container = self
	add_child(_pool)

	player = PlayerTopDown.new()
	player.bullet_pool = _pool
	add_child(player)
	player.died.connect(_on_player_died)

	var hud := CanvasLayer.new()
	_hud_label.position = Vector2(12, 80)
	_hud_label.add_theme_font_size_override("font_size", 20)
	hud.add_child(_hud_label)
	_health_bar.position = Vector2(12, 120)
	_health_bar.custom_minimum_size = Vector2(240, 20)
	_health_bar.show_percentage = false
	_health_bar.max_value = player.health.max_health
	_health_bar.value = player.health.max_health
	hud.add_child(_health_bar)
	add_child(hud)
	player.health.health_changed.connect(func(c: float, _m: float) -> void: _health_bar.value = c)

	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("WASD move  Mouse aim  LMB shoot  Q dash (invulnerable)  Esc pause")
	_next_wave()


func _next_wave() -> void:
	_wave += 1
	var count := 3 + _wave * 2
	for i in count:
		# Stagger spawns with a SceneTree timer instead of a Timer node.
		get_tree().create_timer(i * 0.25).timeout.connect(_spawn_enemy)
	_alive += count
	_update_hud()


func _spawn_enemy() -> void:
	if not is_instance_valid(player):
		return
	var e := EnemyTopDown.new()
	e.target = player
	e.speed = 100.0 + _wave * 12.0
	# Spawn on a random edge, away from the player.
	var edge := randi() % 4
	var p := Vector2.ZERO
	match edge:
		0: p = Vector2(randf_range(_arena.position.x, _arena.end.x), _arena.position.y + 30)
		1: p = Vector2(randf_range(_arena.position.x, _arena.end.x), _arena.end.y - 30)
		2: p = Vector2(_arena.position.x + 30, randf_range(_arena.position.y, _arena.end.y))
		_: p = Vector2(_arena.end.x - 30, randf_range(_arena.position.y, _arena.end.y))
	e.position = p
	e.killed.connect(_on_enemy_killed)
	add_child(e)


func _on_enemy_killed(_e: EnemyTopDown) -> void:
	_alive -= 1
	_score += 10
	_update_hud()
	if _alive <= 0:
		get_tree().create_timer(1.0).timeout.connect(_next_wave)


func _on_player_died() -> void:
	_hud_label.text = "GAME OVER - score %d. Restarting..." % _score
	player.set_physics_process(false)
	await get_tree().create_timer(2.0).timeout
	get_tree().reload_current_scene()


func _update_hud() -> void:
	_hud_label.text = "Wave %d   Enemies %d   Score %d   Bullets in use %d" % [_wave, _alive, _score, _pool.active_count()]


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))
