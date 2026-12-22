extends Node3D
## Interaction demo: a small room with a lit lamp + switch, a locked door that
## needs the key, a key on a table, a chest and some auto-pickup coins.
## Everything is found by PlayerFPS's InteractRay via the "interactable" group.

const PLAYER_SCENE := preload("res://demos/player_fps/player_fps.tscn")

var _nodHud: PlayerHUD
var _nodInvLabel := Label.new()


func _ready() -> void:
	GameState.reset()  # start this demo with an empty inventory
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(40, 40))
	var colWall := Color(0.62, 0.6, 0.55)
	# Room: back wall, sides, and a front wall with a doorway at x = 0.
	LevelBuilder.add_box(self, Vector3(0, 1.5, -8), Vector3(12, 3, 0.3), colWall)
	LevelBuilder.add_box(self, Vector3(-6, 1.5, -4), Vector3(0.3, 3, 8), colWall)
	LevelBuilder.add_box(self, Vector3(6, 1.5, -4), Vector3(0.3, 3, 8), colWall)
	LevelBuilder.add_box(self, Vector3(-3.5, 1.5, 0), Vector3(5, 3, 0.3), colWall)
	LevelBuilder.add_box(self, Vector3(3.5, 1.5, 0), Vector3(5, 3, 0.3), colWall)
	LevelBuilder.add_box(self, Vector3(0, 2.75, 0), Vector3(2, 0.5, 0.3), colWall)
	LevelBuilder.add_box(self, Vector3(0, 3.1, -4), Vector3(12.3, 0.2, 8.3), colWall)  # roof

	var nodDoor := Door.new()
	nodDoor.strRequiredItem = &"key"
	nodDoor.fltWidth = 1.9
	nodDoor.fltHeight = 2.5
	nodDoor.position = Vector3(-0.95, 0, 0)
	add_child(nodDoor)
	nodDoor.opened.connect(func() -> void: _nodHud.toast("The door creaks open"))

	var nodLamp := OmniLight3D.new()
	nodLamp.position = Vector3(0, 2.6, -4)
	nodLamp.omni_range = 9.0
	nodLamp.light_color = Color(1, 0.85, 0.6)
	nodLamp.light_energy = 2.0
	nodLamp.shadow_enabled = true
	add_child(nodLamp)
	var nodSwitch := LightSwitch.new()
	nodSwitch.nodLightArray = [nodLamp]
	nodSwitch.position = Vector3(1.4, 1.3, -0.2)
	nodSwitch.rotation_degrees.y = 180.0
	add_child(nodSwitch)

	var nodChest := Chest.new()
	nodChest.name = "Chest"  # stable name = stable save key
	nodChest.position = Vector3(0, 0, -7)
	add_child(nodChest)
	nodChest.looted.connect(func(_dicContents: Dictionary) -> void: _nodHud.toast("Found potions, coins and a gem!"))

	# The key sits on a table outside.
	LevelBuilder.add_box(self, Vector3(5, 0.45, 6), Vector3(1.5, 0.9, 1), Color(0.45, 0.3, 0.2))
	_make_key_item()
	var nodKey := Pickup.new()
	nodKey.strItemId = &"key"
	nodKey.position = Vector3(5, 1.2, 6)
	add_child(nodKey)
	for intIndex in 5:
		var nodCoin := Pickup.new()
		nodCoin.strItemId = &"coin"
		nodCoin.bolAutoPickup = true
		nodCoin.position = Vector3(-6 + intIndex * 1.5, 0.6, 8)
		add_child(nodCoin)

	var nodPlayer := PLAYER_SCENE.instantiate() as PlayerFPS
	add_child(nodPlayer)
	nodPlayer.teleport(Vector3(0, 0.1, 10), 0.0)
	_nodHud = PlayerHUD.new()
	add_child(_nodHud)
	_nodHud.connect_player(nodPlayer)
	_nodInvLabel.position = Vector2(12, 90)
	_nodHud.add_child(_nodInvLabel)
	GameState.objInventory.changed.connect(_update_inventory_label)
	_update_inventory_label()
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("Look at things and press E.  The house is locked - find the key on the table.  Walk into coins.")


## The key item is created at runtime to show you don't NEED a .tres file:
## ItemData is just a Resource, so ItemData.new() works fine.
func _make_key_item() -> void:
	if ItemDatabase.get_item(&"key"):
		return
	var resKey := ItemData.new()
	resKey.strId = &"key"
	resKey.strDisplayName = "Rusty Key"
	resKey.strDescription = "Opens the house."
	resKey.colColor = Color(0.85, 0.7, 0.3)
	ItemDatabase.register(resKey)


func _update_inventory_label() -> void:
	var strPartArray: Array[String] = []
	for intIndex in GameState.objInventory.size():
		var resItem := GameState.objInventory.get_item_at(intIndex)
		if resItem:
			strPartArray.append("%s x%d" % [resItem.strDisplayName, GameState.objInventory.get_amount_at(intIndex)])
	_nodInvLabel.text = "Carrying: " + (", ".join(strPartArray) if not strPartArray.is_empty() else "nothing")
