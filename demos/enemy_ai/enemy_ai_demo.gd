extends Node3D
## Navigation + AI demo.
##
## Navigation setup (all in code here; normally done in the editor):
##   1. A NavigationRegion3D with a NavigationMesh resource.
##   2. The walkable geometry as CHILDREN of the region (floor, walls).
##   3. bake_navigation_mesh() - builds the navmesh from that geometry.
##      In the editor: select the region > "Bake NavigationMesh".
##   4. Agents (NavigationAgent3D) on that map can now path around walls.
## Moving obstacles at runtime? Use NavigationObstacle3D, or re-bake on a thread.

const ENEMY_SCENE := preload("res://demos/enemy_ai/enemy_3d.tscn")
const PLAYER_SCENE := preload("res://demos/player_fps/player_fps.tscn")

var _nodRegion := NavigationRegion3D.new()
var _nodPlayer: PlayerFPS
var _nodHud: PlayerHUD
var _intKills := 0


func _ready() -> void:
	LevelBuilder.add_environment(self)
	var resNavMesh := NavigationMesh.new()
	resNavMesh.agent_radius = 0.5
	resNavMesh.agent_height = 2.0  # multiples of cell_height avoid precision warnings
	resNavMesh.agent_max_climb = 0.25
	resNavMesh.cell_size = 0.25
	resNavMesh.cell_height = 0.25
	# Parse collision shapes instead of visual meshes (cheaper, matches physics).
	resNavMesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	_nodRegion.navigation_mesh = resNavMesh
	add_child(_nodRegion)

	# Everything under the region is baked into the navmesh.
	LevelBuilder.add_floor(_nodRegion, Vector2(60, 60))
	_build_maze(_nodRegion)
	_nodRegion.bake_finished.connect(_on_bake_finished)
	_nodRegion.bake_navigation_mesh(false)  # false = bake on the main thread (blocks briefly)

	_nodPlayer = PLAYER_SCENE.instantiate() as PlayerFPS
	add_child(_nodPlayer)
	_nodPlayer.teleport(Vector3(0, 0.1, 22), 0.0)
	var nodHp := HealthComponent.new()
	nodHp.name = "HealthComponent"
	nodHp.fltMaxHealth = 100.0
	_nodPlayer.add_child(nodHp)
	nodHp.died.connect(_on_player_died)
	var nodGun := HitscanWeapon.new()
	nodGun.nodShooter = _nodPlayer
	_nodPlayer.nodCamera.add_child(nodGun)

	_nodHud = PlayerHUD.new()
	add_child(_nodHud)
	_nodHud.connect_player(_nodPlayer)
	_nodHud.connect_health(nodHp)
	EventBus.enemy_killed.connect(func(_strEnemyType: StringName) -> void:
		_intKills += 1
		_nodHud.toast("Guard down (%d)" % _intKills))
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("LMB shoot  WASD move.  Guards patrol; get seen and they chase. Break line of sight to lose them.\n" +
		"Labels show each guard's current state.")


func _build_maze(nodParent: Node) -> void:
	var colWall := Color(0.5, 0.52, 0.56)
	# Outer walls
	LevelBuilder.add_box(nodParent, Vector3(0, 1.5, -30), Vector3(60, 3, 1), colWall)
	LevelBuilder.add_box(nodParent, Vector3(0, 1.5, 30), Vector3(60, 3, 1), colWall)
	LevelBuilder.add_box(nodParent, Vector3(-30, 1.5, 0), Vector3(1, 3, 60), colWall)
	LevelBuilder.add_box(nodParent, Vector3(30, 1.5, 0), Vector3(1, 3, 60), colWall)
	# Inner walls with gaps
	LevelBuilder.add_box(nodParent, Vector3(-10, 1.5, 10), Vector3(30, 3, 1), colWall)
	LevelBuilder.add_box(nodParent, Vector3(12, 1.5, -2), Vector3(26, 3, 1), colWall)
	LevelBuilder.add_box(nodParent, Vector3(-8, 1.5, -14), Vector3(1, 3, 22), colWall)
	LevelBuilder.add_box(nodParent, Vector3(4, 1.5, 18), Vector3(1, 3, 10), colWall)
	for vc3CratePos: Vector3 in [Vector3(15, 1, 12), Vector3(-18, 1, -4), Vector3(18, 1, -18), Vector3(-20, 1, 20)]:
		LevelBuilder.add_box(nodParent, vc3CratePos, Vector3(3, 2, 3), Color(0.45, 0.4, 0.35))


func _on_bake_finished() -> void:
	# Agents need one physics frame after a bake before paths are valid.
	await get_tree().physics_frame
	_spawn_guard([Vector3(-20, 0, 0), Vector3(-20, 0, -22), Vector3(-14, 0, -22), Vector3(-14, 0, 0)])
	_spawn_guard([Vector3(20, 0, 8), Vector3(0, 0, 4), Vector3(20, 0, 24)])
	_spawn_guard([Vector3(0, 0, -10), Vector3(22, 0, -10), Vector3(22, 0, -26), Vector3(0, 0, -26)])


func _spawn_guard(vc3PointArray: Array[Vector3]) -> void:
	var nodEnemy3D := ENEMY_SCENE.instantiate() as Enemy3D
	nodEnemy3D.nodTarget = _nodPlayer
	nodEnemy3D.vc3PatrolPointArray = vc3PointArray
	add_child(nodEnemy3D)
	nodEnemy3D.global_position = vc3PointArray[0] + Vector3.UP * 0.1


func _on_player_died() -> void:
	_nodHud.toast("You died. Restarting...")
	_nodPlayer.bolControlsEnabled = false
	await get_tree().create_timer(2.0).timeout
	get_tree().reload_current_scene()
