extends Node
## Tiny unit-test runner (no addon needed). Run headless from the project folder:
##     godot --headless res://tests/run_tests.tscn
## Exit code is 0 when everything passes, 1 otherwise - usable in CI.
##
## It's a scene (not `-s script.gd`) so autoloads like GameState exist.
## Add a test: write a method starting with `test_`; use check()/check_eq().

var _intPassed := 0
var _intFailed := 0
var _strCurrent := ""


func _ready() -> void:
	var strTestArray: Array[String] = []
	for dicMethod in get_method_list():
		if String(dicMethod.name).begins_with("test_"):
			strTestArray.append(dicMethod.name)
	print("[tests] running %d tests" % strTestArray.size())
	for intIndex in strTestArray.size():
		_strCurrent = strTestArray[intIndex]
		GameState.reset()
		print("[tests] (%d/%d) %s" % [intIndex + 1, strTestArray.size(), _strCurrent])
		await call(_strCurrent)
	print("[tests] done: %d passed, %d failed" % [_intPassed, _intFailed])
	get_tree().quit(1 if _intFailed > 0 else 0)


func check(bolCondition: bool, strMessage := "") -> void:
	if bolCondition:
		_intPassed += 1
	else:
		_intFailed += 1
		printerr("[tests]   FAIL in %s: %s" % [_strCurrent, strMessage])


func check_eq(objActual: Variant, objExpected: Variant, strMessage := "") -> void:
	check(objActual == objExpected, "%s expected %s, got %s" % [strMessage, objExpected, objActual])


# --- Inventory -----------------------------------------------------------

func test_inventory_stacking() -> void:
	var objInv := Inventory.new(4)
	var resWood := ItemDatabase.get_item(&"wood")  # max_stack 50
	check_eq(objInv.add_item(resWood, 120), 0, "120 wood fits in 3 stacks")
	check_eq(objInv.count(&"wood"), 120)
	check_eq(objInv.get_amount_at(0), 50)
	check_eq(objInv.get_amount_at(2), 20)
	check_eq(objInv.add_item(resWood, 100), 20, "only 80 more fit")


func test_inventory_remove_and_move() -> void:
	var objInv := Inventory.new(4)
	var resPotion := ItemDatabase.get_item(&"potion")
	objInv.add_item(resPotion, 15)  # 10 + 5
	check_eq(objInv.remove_item(&"potion", 7), 7)
	check_eq(objInv.count(&"potion"), 8)
	objInv.move(0, 3)
	check(objInv.is_slot_empty(0), "slot 0 empty after move")
	check_eq(objInv.get_item_at(3), resPotion)


func test_inventory_merge_on_move() -> void:
	var objInv := Inventory.new(4)
	var resApple := ItemDatabase.get_item(&"apple")  # max 20
	objInv.add_item(resApple, 20)
	objInv.add_item(resApple, 5)
	objInv.remove_at(0, 10)  # slot0: 10, slot1: 5
	objInv.move(1, 0)
	check_eq(objInv.get_amount_at(0), 15, "stacks merged")
	check(objInv.is_slot_empty(1))


func test_inventory_serialization() -> void:
	var objInv := Inventory.new(6)
	objInv.add_item(ItemDatabase.get_item(&"sword"))
	objInv.add_item(ItemDatabase.get_item(&"coin"), 42)
	var objCopy := Inventory.new(6)
	objCopy.from_dict(JSON.parse_string(JSON.stringify(objInv.to_dict())))
	check_eq(objCopy.count(&"coin"), 42)
	check_eq(objCopy.count(&"sword"), 1)


# --- Health ---------------------------------------------------------------

func test_health_component() -> void:
	var nodHp := HealthComponent.new()
	nodHp.fltMaxHealth = 50
	add_child(nodHp)
	var bolDiedArray := [false]
	nodHp.died.connect(func() -> void: bolDiedArray[0] = true)
	nodHp.damage(20)
	check_eq(nodHp.fltCurrentHealth, 30.0)
	nodHp.heal(100)
	check_eq(nodHp.fltCurrentHealth, 50.0, "heal clamps to max")
	nodHp.damage(60)
	check(bolDiedArray[0], "died emitted")
	nodHp.damage(10)
	check_eq(nodHp.fltCurrentHealth, 0.0, "no damage after death")
	nodHp.queue_free()


# --- Quests + EventBus -----------------------------------------------------

func test_quest_progress() -> void:
	QuestManager.start_quest(&"slime_trouble")
	for intIndex in 3:
		EventBus.enemy_killed.emit(&"slime")
	check_eq(QuestManager.get_progress(&"slime_trouble", 0), 3)
	check_eq(QuestManager.get_status(&"slime_trouble"), QuestManager.Status.ACTIVE)
	EventBus.location_reached.emit(&"village")
	check_eq(QuestManager.get_status(&"slime_trouble"), QuestManager.Status.COMPLETED)
	check_eq(GameState.intGold, 50, "reward paid")


func test_quest_order() -> void:
	QuestManager.start_quest(&"slime_trouble")
	EventBus.location_reached.emit(&"village")  # too early: objective 1 isn't done
	check_eq(QuestManager.get_progress(&"slime_trouble", 1), 0, "objectives complete in order")


# --- Dialogue ----------------------------------------------------------------

func test_dialogue_conditions() -> void:
	GameState.intGold = 12
	check(DialogueRunner.check_condition("gold>=10"))
	check(not DialogueRunner.check_condition("gold<5"))
	check(not DialogueRunner.check_condition("flag:met"))
	GameState.set_flag(&"met")
	check(DialogueRunner.check_condition("flag:met"))
	check(DialogueRunner.check_condition("!has_item:gem"))
	DialogueRunner.run_actions(["give_item:gem:1", "take_gold:2"])
	check(DialogueRunner.check_condition("has_item:gem"))
	check_eq(GameState.intGold, 10)


# --- Save system ------------------------------------------------------------

func test_save_roundtrip() -> void:
	GameState.strPlayerName = "Tester"
	GameState.intGold = 321
	GameState.set_flag(&"door_open")
	GameState.objInventory.add_item(ItemDatabase.get_item(&"gem"), 2)
	check_eq(SaveManager.save_game(99), OK)
	GameState.reset()
	check_eq(SaveManager.load_game(99), OK)
	check_eq(GameState.strPlayerName, "Tester")
	check_eq(GameState.intGold, 321)
	check(GameState.has_flag(&"door_open"))
	check_eq(GameState.objInventory.count(&"gem"), 2)
	SaveManager.delete_slot(99)
	check(not SaveManager.slot_exists(99))


func test_save_migration() -> void:
	var dicOld := {"version": 1, "gold": 77, "game": {}}
	var dicMigrated := SaveManager.migrate(dicOld)
	check_eq(dicMigrated["version"], SaveManager.SAVE_VERSION)
	check_eq(dicMigrated["game"]["gold"], 77)


# --- State machine --------------------------------------------------------

func test_state_machine() -> void:
	var nodActor := Node.new()
	var nodStateMachine := StateMachine.new()
	var nodStateA := State.new()
	nodStateA.name = "A"
	var nodStateB := State.new()
	nodStateB.name = "B"
	nodStateMachine.add_child(nodStateA)
	nodStateMachine.add_child(nodStateB)
	nodStateMachine.nodInitialState = nodStateA
	nodActor.add_child(nodStateMachine)
	add_child(nodActor)
	await get_tree().process_frame
	check_eq(nodStateMachine.nodCurrent, nodStateA, "starts in initial state")
	nodStateA.finished.emit(&"B", {})
	check_eq(nodStateMachine.nodCurrent, nodStateB, "state requested a transition")
	nodActor.queue_free()


# --- Object pool ----------------------------------------------------------

func test_object_pool() -> void:
	var nodPool := ObjectPool.new()
	# A plain Node2D scene: (real bullets return themselves when their lifetime
	# runs out, which would make this test timing-dependent).
	var resPacked := PackedScene.new()
	resPacked.pack(Node2D.new())
	nodPool.resScene = resPacked
	nodPool.intInitialSize = 2
	nodPool.intMaxSize = 3
	nodPool.nodContainer = self
	add_child(nodPool)
	await get_tree().process_frame
	var nodFirst := nodPool.acquire()
	var nodSecond := nodPool.acquire()
	var nodThird := nodPool.acquire()
	check(nodFirst and nodSecond and nodThird, "grows up to max_size")
	check(nodPool.acquire() == null, "returns null when exhausted")
	nodPool.release(nodFirst)
	await get_tree().process_frame  # release is deferred
	await get_tree().process_frame
	check_eq(nodPool.acquire(), nodFirst, "reuses released instance")
	nodPool.queue_free()


# --- Vehicles: one E press must enter and STAY in the car (regression) ----

func test_vehicle_enter_exit() -> void:
	var nodDemo: Node3D = load("res://demos/vehicle/vehicle_demo.tscn").instantiate()
	add_child(nodDemo)
	await get_tree().create_timer(0.5).timeout
	for nodVehicle: Node in [nodDemo.nodCar, nodDemo.nodBallCar]:
		var vc3Target: Vector3 = nodVehicle.global_position if nodVehicle is Car else (nodVehicle as BallCar).nodModel.global_position
		# Stand 4.5 m behind the vehicle (along +Z), facing -Z, looking slightly down at it.
		nodDemo.nodPlayer.teleport(Vector3(vc3Target.x, 0.1, vc3Target.z + 4.5), 0.0)
		nodDemo.nodPlayer.nodHead.rotation.x = deg_to_rad(-15)
		await get_tree().create_timer(0.3).timeout
		check_eq(nodDemo.nodPlayer._nodCurrentTarget, nodVehicle, "%s is targeted" % nodVehicle.name)
		await _tap_key(KEY_E)
		check_eq(nodVehicle.nodDriver, nodDemo.nodPlayer, "%s: one E press enters (and stays in)" % nodVehicle.name)
		check(not nodDemo.nodPlayer.visible, "player hidden while driving")
		await _tap_key(KEY_E)
		check(nodVehicle.nodDriver == null, "%s: second E press exits" % nodVehicle.name)
		check(nodDemo.nodPlayer.visible, "player visible again")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	nodDemo.queue_free()
	await get_tree().process_frame


func _tap_key(intKey: Key) -> void:
	var resDown := InputEventKey.new()
	resDown.physical_keycode = intKey
	resDown.pressed = true
	Input.parse_input_event(resDown)
	await get_tree().physics_frame
	var resInputEventKey := InputEventKey.new()
	resInputEventKey.physical_keycode = intKey
	Input.parse_input_event(resInputEventKey)
	await get_tree().create_timer(0.15).timeout


# --- Ship builder: mount rules, drag & drop with real mouse events, save/load -----

func test_ship_loadout() -> void:
	var nodDemo: Node3D = load("res://demos/ship_builder/ship_builder_demo.tscn").instantiate()
	add_child(nodDemo)
	await get_tree().process_frame
	await get_tree().physics_frame
	var dicById := {}
	for nodShipPart: ShipPart in nodDemo.nodPartArray:
		dicById[nodShipPart.strPartId] = nodShipPart
	var objMount := func(strId: String) -> MountPoint:
		for nodMountPoint: MountPoint in nodDemo.nodMountArray:
			if nodMountPoint.strMountId == StringName(strId):
				return nodMountPoint
		return null
	var nodTurret: ShipPart = dicById[&"heavy_turret_1"]
	var nodEngine: ShipPart = dicById[&"engine_1"]
	var nodCannon: ShipPart = dicById[&"cannon_1"]
	# Rules
	check(objMount.call("turret_fore").can_accept(nodTurret), "large weapon fits large weapon mount")
	check(not objMount.call("port_gun_1").can_accept(nodTurret), "large part doesn't fit small mount")
	check(not objMount.call("port_gun_1").can_accept(nodEngine), "engine doesn't fit gun mount")
	check(objMount.call("engine_port").can_accept(nodEngine))
	# Drag with the mouse: valid drop
	await _drag(nodDemo, nodTurret, objMount.call("turret_fore"))
	check_eq(nodTurret.nodMount, objMount.call("turret_fore"), "turret dropped on turret_fore")
	# Invalid drop goes back to where it came from
	var nodEngineHome: MountPoint = nodEngine.nodMount
	await _drag(nodDemo, nodEngine, objMount.call("port_gun_1"))
	check_eq(nodEngine.nodMount, nodEngineHome, "engine refused by gun mount, returned to storage")
	# Swap: cannon onto the occupied turret_fore -> turret goes to the cannon's slot
	var nodCannonHome: MountPoint = nodCannon.nodMount
	await _drag(nodDemo, nodCannon, objMount.call("turret_fore"))
	check_eq(nodCannon.nodMount, objMount.call("turret_fore"), "cannon took turret_fore")
	check_eq(nodTurret.nodMount, nodCannonHome, "turret swapped back to the cannon's storage slot")
	# Save, clear, load
	nodDemo.attach(nodEngine, objMount.call("engine_port"), false)
	var strPath := "user://test_loadout.json"
	check_eq(nodDemo.save_loadout(strPath), OK)
	var dicSaved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(strPath))
	check_eq(dicSaved["mounts"]["turret_fore"]["part_id"], "cannon_1", "file records cannon_1 on turret_fore")
	check(dicSaved["mounts"]["bridge_top"] == null, "empty mounts saved as null")
	nodDemo.clear_ship()
	check(objMount.call("turret_fore").is_free(), "clear empties the ship")
	var strProblemArray: PackedStringArray = nodDemo.load_loadout(strPath)
	check(strProblemArray.is_empty(), "load had no problems: %s" % strProblemArray)
	check_eq(nodCannon.nodMount, objMount.call("turret_fore"), "cannon restored")
	check_eq(nodEngine.nodMount, objMount.call("engine_port"), "engine restored")
	# Hand-edited file breaking the rules is rejected, not applied
	dicSaved["mounts"]["port_gun_1"] = {"part_id": "engine_2", "part_type": "engine", "yaw": 0}
	var objFileAccess := FileAccess.open(strPath, FileAccess.WRITE)
	objFileAccess.store_string(JSON.stringify(dicSaved))
	objFileAccess.close()
	strProblemArray = nodDemo.load_loadout(strPath)
	check_eq(strProblemArray.size(), 1, "illegal assignment reported")
	check(dicById[&"engine_2"].nodMount.bolIsStorage, "illegal part left in storage")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(strPath))
	nodDemo.queue_free()
	await get_tree().process_frame


func _drag(nodDemo: Node3D, nodPart: ShipPart, nodMountPoint: MountPoint) -> void:
	var nodCam: Camera3D = nodDemo._nodCam
	var vc2Start := nodCam.unproject_position(nodPart.global_position + Vector3.UP * 0.4)
	var vc2End := nodCam.unproject_position(nodMountPoint.global_position)
	await _mouse_button(vc2Start, true)
	for intIndex in 6:
		var resInputEventMouseMotion := InputEventMouseMotion.new()
		resInputEventMouseMotion.position = _to_window(vc2Start.lerp(vc2End, (intIndex + 1) / 6.0))
		resInputEventMouseMotion.global_position = resInputEventMouseMotion.position
		Input.parse_input_event(resInputEventMouseMotion)
		await get_tree().physics_frame
	await _mouse_button(vc2End, false)
	await get_tree().create_timer(0.3).timeout  # let the snap tween finish


func _mouse_button(vc2Pos: Vector2, bolPressed: bool) -> void:
	var resInputEventMouseButton := InputEventMouseButton.new()
	resInputEventMouseButton.button_index = MOUSE_BUTTON_LEFT
	resInputEventMouseButton.pressed = bolPressed
	resInputEventMouseButton.position = _to_window(vc2Pos)
	resInputEventMouseButton.global_position = resInputEventMouseButton.position
	Input.parse_input_event(resInputEventMouseButton)
	await get_tree().physics_frame


## Input events arrive in WINDOW pixels and are mapped into the viewport by the
## stretch settings. unproject_position() gives VIEWPORT pixels, so convert
## (they differ whenever the window isn't exactly the base resolution).
func _to_window(vc2ViewportPos: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * vc2ViewportPos
