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

var _region := NavigationRegion3D.new()
var _player: PlayerFPS
var _hud: PlayerHUD
var _kills := 0


func _ready() -> void:
	LevelBuilder.add_environment(self)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0  # multiples of cell_height avoid precision warnings
	nav_mesh.agent_max_climb = 0.25
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	# Parse collision shapes instead of visual meshes (cheaper, matches physics).
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	_region.navigation_mesh = nav_mesh
	add_child(_region)

	# Everything under the region is baked into the navmesh.
	LevelBuilder.add_floor(_region, Vector2(60, 60))
	_build_maze(_region)
	_region.bake_finished.connect(_on_bake_finished)
	_region.bake_navigation_mesh(false)  # false = bake on the main thread (blocks briefly)

	_player = PLAYER_SCENE.instantiate() as PlayerFPS
	add_child(_player)
	_player.teleport(Vector3(0, 0.1, 22), 0.0)
	var hp := HealthComponent.new()
	hp.name = "HealthComponent"
	hp.max_health = 100.0
	_player.add_child(hp)
	hp.died.connect(_on_player_died)
	var gun := HitscanWeapon.new()
	gun.shooter = _player
	_player.camera.add_child(gun)

	_hud = PlayerHUD.new()
	add_child(_hud)
	_hud.connect_player(_player)
	_hud.connect_health(hp)
	EventBus.enemy_killed.connect(func(_t: StringName) -> void:
		_kills += 1
		_hud.toast("Guard down (%d)" % _kills))
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("LMB shoot  WASD move.  Guards patrol; get seen and they chase. Break line of sight to lose them.\n" +
		"Labels show each guard's current state.")


func _build_maze(parent: Node) -> void:
	var wall := Color(0.5, 0.52, 0.56)
	# Outer walls
	LevelBuilder.add_box(parent, Vector3(0, 1.5, -30), Vector3(60, 3, 1), wall)
	LevelBuilder.add_box(parent, Vector3(0, 1.5, 30), Vector3(60, 3, 1), wall)
	LevelBuilder.add_box(parent, Vector3(-30, 1.5, 0), Vector3(1, 3, 60), wall)
	LevelBuilder.add_box(parent, Vector3(30, 1.5, 0), Vector3(1, 3, 60), wall)
	# Inner walls with gaps
	LevelBuilder.add_box(parent, Vector3(-10, 1.5, 10), Vector3(30, 3, 1), wall)
	LevelBuilder.add_box(parent, Vector3(12, 1.5, -2), Vector3(26, 3, 1), wall)
	LevelBuilder.add_box(parent, Vector3(-8, 1.5, -14), Vector3(1, 3, 22), wall)
	LevelBuilder.add_box(parent, Vector3(4, 1.5, 18), Vector3(1, 3, 10), wall)
	for p in [Vector3(15, 1, 12), Vector3(-18, 1, -4), Vector3(18, 1, -18), Vector3(-20, 1, 20)]:
		LevelBuilder.add_box(parent, p, Vector3(3, 2, 3), Color(0.45, 0.4, 0.35))


func _on_bake_finished() -> void:
	# Agents need one physics frame after a bake before paths are valid.
	await get_tree().physics_frame
	_spawn_guard([Vector3(-20, 0, 0), Vector3(-20, 0, -22), Vector3(-14, 0, -22), Vector3(-14, 0, 0)])
	_spawn_guard([Vector3(20, 0, 8), Vector3(0, 0, 4), Vector3(20, 0, 24)])
	_spawn_guard([Vector3(0, 0, -10), Vector3(22, 0, -10), Vector3(22, 0, -26), Vector3(0, 0, -26)])


func _spawn_guard(points: Array[Vector3]) -> void:
	var e := ENEMY_SCENE.instantiate() as Enemy3D
	e.target = _player
	e.patrol_points = points
	add_child(e)
	e.global_position = points[0] + Vector3.UP * 0.1


func _on_player_died() -> void:
	_hud.toast("You died. Restarting...")
	_player.controls_enabled = false
	await get_tree().create_timer(2.0).timeout
	get_tree().reload_current_scene()
