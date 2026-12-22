extends Node
## Tiny unit-test runner (no addon needed). Run headless from the project folder:
##     godot --headless res://tests/run_tests.tscn
## Exit code is 0 when everything passes, 1 otherwise - usable in CI.
##
## It's a scene (not `-s script.gd`) so autoloads like GameState exist.
## Add a test: write a method starting with `test_`; use check()/check_eq().

var _passed := 0
var _failed := 0
var _current := ""


func _ready() -> void:
	var tests: Array[String] = []
	for m in get_method_list():
		if String(m.name).begins_with("test_"):
			tests.append(m.name)
	print("[tests] running %d tests" % tests.size())
	for i in tests.size():
		_current = tests[i]
		GameState.reset()
		print("[tests] (%d/%d) %s" % [i + 1, tests.size(), _current])
		await call(_current)
	print("[tests] done: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func check(condition: bool, message := "") -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("[tests]   FAIL in %s: %s" % [_current, message])


func check_eq(actual: Variant, expected: Variant, message := "") -> void:
	check(actual == expected, "%s expected %s, got %s" % [message, expected, actual])


# --- Inventory -----------------------------------------------------------

func test_inventory_stacking() -> void:
	var inv := Inventory.new(4)
	var wood := ItemDatabase.get_item(&"wood")  # max_stack 50
	check_eq(inv.add_item(wood, 120), 0, "120 wood fits in 3 stacks")
	check_eq(inv.count(&"wood"), 120)
	check_eq(inv.get_amount_at(0), 50)
	check_eq(inv.get_amount_at(2), 20)
	check_eq(inv.add_item(wood, 100), 20, "only 80 more fit")


func test_inventory_remove_and_move() -> void:
	var inv := Inventory.new(4)
	var potion := ItemDatabase.get_item(&"potion")
	inv.add_item(potion, 15)  # 10 + 5
	check_eq(inv.remove_item(&"potion", 7), 7)
	check_eq(inv.count(&"potion"), 8)
	inv.move(0, 3)
	check(inv.is_slot_empty(0), "slot 0 empty after move")
	check_eq(inv.get_item_at(3), potion)


func test_inventory_merge_on_move() -> void:
	var inv := Inventory.new(4)
	var apple := ItemDatabase.get_item(&"apple")  # max 20
	inv.add_item(apple, 20)
	inv.add_item(apple, 5)
	inv.remove_at(0, 10)  # slot0: 10, slot1: 5
	inv.move(1, 0)
	check_eq(inv.get_amount_at(0), 15, "stacks merged")
	check(inv.is_slot_empty(1))


func test_inventory_serialization() -> void:
	var inv := Inventory.new(6)
	inv.add_item(ItemDatabase.get_item(&"sword"))
	inv.add_item(ItemDatabase.get_item(&"coin"), 42)
	var copy := Inventory.new(6)
	copy.from_dict(JSON.parse_string(JSON.stringify(inv.to_dict())))
	check_eq(copy.count(&"coin"), 42)
	check_eq(copy.count(&"sword"), 1)


# --- Health ---------------------------------------------------------------

func test_health_component() -> void:
	var hp := HealthComponent.new()
	hp.max_health = 50
	add_child(hp)
	var died := [false]
	hp.died.connect(func() -> void: died[0] = true)
	hp.damage(20)
	check_eq(hp.current_health, 30.0)
	hp.heal(100)
	check_eq(hp.current_health, 50.0, "heal clamps to max")
	hp.damage(60)
	check(died[0], "died emitted")
	hp.damage(10)
	check_eq(hp.current_health, 0.0, "no damage after death")
	hp.queue_free()


# --- Quests + EventBus -----------------------------------------------------

func test_quest_progress() -> void:
	QuestManager.start_quest(&"slime_trouble")
	for i in 3:
		EventBus.enemy_killed.emit(&"slime")
	check_eq(QuestManager.get_progress(&"slime_trouble", 0), 3)
	check_eq(QuestManager.get_status(&"slime_trouble"), QuestManager.Status.ACTIVE)
	EventBus.location_reached.emit(&"village")
	check_eq(QuestManager.get_status(&"slime_trouble"), QuestManager.Status.COMPLETED)
	check_eq(GameState.gold, 50, "reward paid")


func test_quest_order() -> void:
	QuestManager.start_quest(&"slime_trouble")
	EventBus.location_reached.emit(&"village")  # too early: objective 1 isn't done
	check_eq(QuestManager.get_progress(&"slime_trouble", 1), 0, "objectives complete in order")


# --- Dialogue ----------------------------------------------------------------

func test_dialogue_conditions() -> void:
	GameState.gold = 12
	check(DialogueRunner.check_condition("gold>=10"))
	check(not DialogueRunner.check_condition("gold<5"))
	check(not DialogueRunner.check_condition("flag:met"))
	GameState.set_flag(&"met")
	check(DialogueRunner.check_condition("flag:met"))
	check(DialogueRunner.check_condition("!has_item:gem"))
	DialogueRunner.run_actions(["give_item:gem:1", "take_gold:2"])
	check(DialogueRunner.check_condition("has_item:gem"))
	check_eq(GameState.gold, 10)


# --- Save system ------------------------------------------------------------

func test_save_roundtrip() -> void:
	GameState.player_name = "Tester"
	GameState.gold = 321
	GameState.set_flag(&"door_open")
	GameState.inventory.add_item(ItemDatabase.get_item(&"gem"), 2)
	check_eq(SaveManager.save_game(99), OK)
	GameState.reset()
	check_eq(SaveManager.load_game(99), OK)
	check_eq(GameState.player_name, "Tester")
	check_eq(GameState.gold, 321)
	check(GameState.has_flag(&"door_open"))
	check_eq(GameState.inventory.count(&"gem"), 2)
	SaveManager.delete_slot(99)
	check(not SaveManager.slot_exists(99))


func test_save_migration() -> void:
	var old := {"version": 1, "gold": 77, "game": {}}
	var migrated := SaveManager.migrate(old)
	check_eq(migrated["version"], SaveManager.SAVE_VERSION)
	check_eq(migrated["game"]["gold"], 77)


# --- State machine --------------------------------------------------------

func test_state_machine() -> void:
	var actor := Node.new()
	var sm := StateMachine.new()
	var a := State.new()
	a.name = "A"
	var b := State.new()
	b.name = "B"
	sm.add_child(a)
	sm.add_child(b)
	sm.initial_state = a
	actor.add_child(sm)
	add_child(actor)
	await get_tree().process_frame
	check_eq(sm.current, a, "starts in initial state")
	a.finished.emit(&"B", {})
	check_eq(sm.current, b, "state requested a transition")
	actor.queue_free()


# --- Object pool ----------------------------------------------------------

func test_object_pool() -> void:
	var pool := ObjectPool.new()
	# A plain Node2D scene: (real bullets return themselves when their lifetime
	# runs out, which would make this test timing-dependent).
	var packed := PackedScene.new()
	packed.pack(Node2D.new())
	pool.scene = packed
	pool.initial_size = 2
	pool.max_size = 3
	pool.container = self
	add_child(pool)
	await get_tree().process_frame
	var a := pool.acquire()
	var b := pool.acquire()
	var c := pool.acquire()
	check(a and b and c, "grows up to max_size")
	check(pool.acquire() == null, "returns null when exhausted")
	pool.release(a)
	await get_tree().process_frame  # release is deferred
	await get_tree().process_frame
	check_eq(pool.acquire(), a, "reuses released instance")
	pool.queue_free()


# --- Vehicles: one E press must enter and STAY in the car (regression) ----

func test_vehicle_enter_exit() -> void:
	var demo: Node3D = load("res://demos/vehicle/vehicle_demo.tscn").instantiate()
	add_child(demo)
	await get_tree().create_timer(0.5).timeout
	for vehicle: Node in [demo.car, demo.ball_car]:
		var target: Vector3 = vehicle.global_position if vehicle is Car else (vehicle as BallCar).model.global_position
		# Stand 4.5 m behind the vehicle (along +Z), facing -Z, looking slightly down at it.
		demo.player.teleport(Vector3(target.x, 0.1, target.z + 4.5), 0.0)
		demo.player.head.rotation.x = deg_to_rad(-15)
		await get_tree().create_timer(0.3).timeout
		check_eq(demo.player._current_target, vehicle, "%s is targeted" % vehicle.name)
		await _tap_key(KEY_E)
		check_eq(vehicle.driver, demo.player, "%s: one E press enters (and stays in)" % vehicle.name)
		check(not demo.player.visible, "player hidden while driving")
		await _tap_key(KEY_E)
		check(vehicle.driver == null, "%s: second E press exits" % vehicle.name)
		check(demo.player.visible, "player visible again")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	demo.queue_free()
	await get_tree().process_frame


func _tap_key(key: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = key
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().physics_frame
	var up := InputEventKey.new()
	up.physical_keycode = key
	Input.parse_input_event(up)
	await get_tree().create_timer(0.15).timeout


# --- Ship builder: mount rules, drag & drop with real mouse events, save/load -----

func test_ship_loadout() -> void:
	var demo: Node3D = load("res://demos/ship_builder/ship_builder_demo.tscn").instantiate()
	add_child(demo)
	await get_tree().process_frame
	await get_tree().physics_frame
	var by_id := {}
	for p: ShipPart in demo.parts:
		by_id[p.part_id] = p
	var mount := func(id: String) -> MountPoint:
		for m: MountPoint in demo.mounts:
			if m.mount_id == StringName(id):
				return m
		return null
	var turret: ShipPart = by_id[&"heavy_turret_1"]
	var engine: ShipPart = by_id[&"engine_1"]
	var cannon: ShipPart = by_id[&"cannon_1"]
	# Rules
	check(mount.call("turret_fore").can_accept(turret), "large weapon fits large weapon mount")
	check(not mount.call("port_gun_1").can_accept(turret), "large part doesn't fit small mount")
	check(not mount.call("port_gun_1").can_accept(engine), "engine doesn't fit gun mount")
	check(mount.call("engine_port").can_accept(engine))
	# Drag with the mouse: valid drop
	await _drag(demo, turret, mount.call("turret_fore"))
	check_eq(turret.mount, mount.call("turret_fore"), "turret dropped on turret_fore")
	# Invalid drop goes back to where it came from
	var engine_home: MountPoint = engine.mount
	await _drag(demo, engine, mount.call("port_gun_1"))
	check_eq(engine.mount, engine_home, "engine refused by gun mount, returned to storage")
	# Swap: cannon onto the occupied turret_fore -> turret goes to the cannon's slot
	var cannon_home: MountPoint = cannon.mount
	await _drag(demo, cannon, mount.call("turret_fore"))
	check_eq(cannon.mount, mount.call("turret_fore"), "cannon took turret_fore")
	check_eq(turret.mount, cannon_home, "turret swapped back to the cannon's storage slot")
	# Save, clear, load
	demo.attach(engine, mount.call("engine_port"), false)
	var path := "user://test_loadout.json"
	check_eq(demo.save_loadout(path), OK)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check_eq(saved["mounts"]["turret_fore"]["part_id"], "cannon_1", "file records cannon_1 on turret_fore")
	check(saved["mounts"]["bridge_top"] == null, "empty mounts saved as null")
	demo.clear_ship()
	check(mount.call("turret_fore").is_free(), "clear empties the ship")
	var problems: PackedStringArray = demo.load_loadout(path)
	check(problems.is_empty(), "load had no problems: %s" % problems)
	check_eq(cannon.mount, mount.call("turret_fore"), "cannon restored")
	check_eq(engine.mount, mount.call("engine_port"), "engine restored")
	# Hand-edited file breaking the rules is rejected, not applied
	saved["mounts"]["port_gun_1"] = {"part_id": "engine_2", "part_type": "engine", "yaw": 0}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(saved))
	f.close()
	problems = demo.load_loadout(path)
	check_eq(problems.size(), 1, "illegal assignment reported")
	check(by_id[&"engine_2"].mount.is_storage, "illegal part left in storage")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	demo.queue_free()
	await get_tree().process_frame


func _drag(demo: Node3D, part: ShipPart, to: MountPoint) -> void:
	var cam: Camera3D = demo._cam
	var start := cam.unproject_position(part.global_position + Vector3.UP * 0.4)
	var end := cam.unproject_position(to.global_position)
	await _mouse_button(start, true)
	for i in 6:
		var m := InputEventMouseMotion.new()
		m.position = _to_window(start.lerp(end, (i + 1) / 6.0))
		m.global_position = m.position
		Input.parse_input_event(m)
		await get_tree().physics_frame
	await _mouse_button(end, false)
	await get_tree().create_timer(0.3).timeout  # let the snap tween finish


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _to_window(pos)
	e.global_position = e.position
	Input.parse_input_event(e)
	await get_tree().physics_frame


## Input events arrive in WINDOW pixels and are mapped into the viewport by the
## stretch settings. unproject_position() gives VIEWPORT pixels, so convert
## (they differ whenever the window isn't exactly the base resolution).
func _to_window(viewport_pos: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * viewport_pos
