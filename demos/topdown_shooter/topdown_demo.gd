extends Node2D
## Top-down arena with enemy waves. Shows wiring the pieces together:
## ObjectPool for bullets, a Timer-driven spawner, HUD bound to signals,
## and a game-over/restart flow.

var nodPlayer: PlayerTopDown
var _intWave := 0
var _intAlive := 0
var _intScore := 0
var _nodHudLabel := Label.new()
var _nodHealthBar := ProgressBar.new()
var _nodPool := ObjectPool.new()
var _objArena := Rect2(-640, -400, 1280, 800)


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.13, 0.12))
	var nodFloorPoly := LevelBuilder.make_rect_polygon(_objArena.size, Color(0.18, 0.2, 0.18))
	nodFloorPoly.position = _objArena.get_center()
	add_child(nodFloorPoly)
	var fltWallThickness := 30.0
	LevelBuilder.add_rect_2d(self, Rect2(_objArena.position.x - fltWallThickness, _objArena.position.y - fltWallThickness, _objArena.size.x + fltWallThickness * 2, fltWallThickness))
	LevelBuilder.add_rect_2d(self, Rect2(_objArena.position.x - fltWallThickness, _objArena.end.y, _objArena.size.x + fltWallThickness * 2, fltWallThickness))
	LevelBuilder.add_rect_2d(self, Rect2(_objArena.position.x - fltWallThickness, _objArena.position.y, fltWallThickness, _objArena.size.y))
	LevelBuilder.add_rect_2d(self, Rect2(_objArena.end.x, _objArena.position.y, fltWallThickness, _objArena.size.y))
	for objObstacleRect: Rect2 in [Rect2(-300, -150, 80, 80), Rect2(220, 120, 80, 80), Rect2(-60, 200, 120, 30), Rect2(150, -250, 30, 140)]:
		LevelBuilder.add_rect_2d(self, objObstacleRect, Color(0.3, 0.33, 0.3))

	_nodPool.resScene = preload("res://demos/topdown_shooter/bullet.tscn")
	_nodPool.intInitialSize = 40
	_nodPool.nodContainer = self
	add_child(_nodPool)

	nodPlayer = PlayerTopDown.new()
	nodPlayer.nodBulletPool = _nodPool
	add_child(nodPlayer)
	nodPlayer.died.connect(_on_player_died)

	var nodHud := CanvasLayer.new()
	_nodHudLabel.position = Vector2(12, 80)
	_nodHudLabel.add_theme_font_size_override("font_size", 20)
	nodHud.add_child(_nodHudLabel)
	_nodHealthBar.position = Vector2(12, 120)
	_nodHealthBar.custom_minimum_size = Vector2(240, 20)
	_nodHealthBar.show_percentage = false
	_nodHealthBar.max_value = nodPlayer.nodHealth.fltMaxHealth
	_nodHealthBar.value = nodPlayer.nodHealth.fltMaxHealth
	nodHud.add_child(_nodHealthBar)
	add_child(nodHud)
	nodPlayer.nodHealth.health_changed.connect(func(fltCurrent: float, _fltMaximum: float) -> void: _nodHealthBar.value = fltCurrent)

	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("WASD move  Mouse aim  LMB shoot  Q dash (invulnerable)  Esc pause")
	_next_wave()


func _next_wave() -> void:
	_intWave += 1
	var intCount := 3 + _intWave * 2
	for intIndex in intCount:
		# Stagger spawns with a SceneTree timer instead of a Timer node.
		get_tree().create_timer(intIndex * 0.25).timeout.connect(_spawn_enemy)
	_intAlive += intCount
	_update_hud()


func _spawn_enemy() -> void:
	if not is_instance_valid(nodPlayer):
		return
	var nodEnemyTopDown := EnemyTopDown.new()
	nodEnemyTopDown.nodTarget = nodPlayer
	nodEnemyTopDown.fltSpeed = 100.0 + _intWave * 12.0
	# Spawn on a random edge, away from the player.
	var intEdge := randi() % 4
	var vc2SpawnPos := Vector2.ZERO
	match intEdge:
		0: vc2SpawnPos = Vector2(randf_range(_objArena.position.x, _objArena.end.x), _objArena.position.y + 30)
		1: vc2SpawnPos = Vector2(randf_range(_objArena.position.x, _objArena.end.x), _objArena.end.y - 30)
		2: vc2SpawnPos = Vector2(_objArena.position.x + 30, randf_range(_objArena.position.y, _objArena.end.y))
		_: vc2SpawnPos = Vector2(_objArena.end.x - 30, randf_range(_objArena.position.y, _objArena.end.y))
	nodEnemyTopDown.position = vc2SpawnPos
	nodEnemyTopDown.killed.connect(_on_enemy_killed)
	add_child(nodEnemyTopDown)


func _on_enemy_killed(_nodEnemyTopDown: EnemyTopDown) -> void:
	_intAlive -= 1
	_intScore += 10
	_update_hud()
	if _intAlive <= 0:
		get_tree().create_timer(1.0).timeout.connect(_next_wave)


func _on_player_died() -> void:
	_nodHudLabel.text = "GAME OVER - score %d. Restarting..." % _intScore
	nodPlayer.set_physics_process(false)
	await get_tree().create_timer(2.0).timeout
	get_tree().reload_current_scene()


func _update_hud() -> void:
	_nodHudLabel.text = "Wave %d   Enemies %d   Score %d   Bullets in use %d" % [_intWave, _intAlive, _intScore, _nodPool.active_count()]


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))
