extends Node3D
## Interaction demo: a small room with a lit lamp + switch, a locked door that
## needs the key, a key on a table, a chest and some auto-pickup coins.
## Everything is found by PlayerFPS's InteractRay via the "interactable" group.

const PLAYER_SCENE := preload("res://demos/player_fps/player_fps.tscn")

var _hud: PlayerHUD
var _inv_label := Label.new()


func _ready() -> void:
	GameState.reset()  # start this demo with an empty inventory
	LevelBuilder.add_environment(self)
	LevelBuilder.add_floor(self, Vector2(40, 40))
	var wall := Color(0.62, 0.6, 0.55)
	# Room: back wall, sides, and a front wall with a doorway at x = 0.
	LevelBuilder.add_box(self, Vector3(0, 1.5, -8), Vector3(12, 3, 0.3), wall)
	LevelBuilder.add_box(self, Vector3(-6, 1.5, -4), Vector3(0.3, 3, 8), wall)
	LevelBuilder.add_box(self, Vector3(6, 1.5, -4), Vector3(0.3, 3, 8), wall)
	LevelBuilder.add_box(self, Vector3(-3.5, 1.5, 0), Vector3(5, 3, 0.3), wall)
	LevelBuilder.add_box(self, Vector3(3.5, 1.5, 0), Vector3(5, 3, 0.3), wall)
	LevelBuilder.add_box(self, Vector3(0, 2.75, 0), Vector3(2, 0.5, 0.3), wall)
	LevelBuilder.add_box(self, Vector3(0, 3.1, -4), Vector3(12.3, 0.2, 8.3), wall)  # roof

	var door := Door.new()
	door.required_item = &"key"
	door.width = 1.9
	door.height = 2.5
	door.position = Vector3(-0.95, 0, 0)
	add_child(door)
	door.opened.connect(func() -> void: _hud.toast("The door creaks open"))

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.6, -4)
	lamp.omni_range = 9.0
	lamp.light_color = Color(1, 0.85, 0.6)
	lamp.light_energy = 2.0
	lamp.shadow_enabled = true
	add_child(lamp)
	var switch := LightSwitch.new()
	switch.lights = [lamp]
	switch.position = Vector3(1.4, 1.3, -0.2)
	switch.rotation_degrees.y = 180.0
	add_child(switch)

	var chest := Chest.new()
	chest.name = "Chest"  # stable name = stable save key
	chest.position = Vector3(0, 0, -7)
	add_child(chest)
	chest.looted.connect(func(_c: Dictionary) -> void: _hud.toast("Found potions, coins and a gem!"))

	# The key sits on a table outside.
	LevelBuilder.add_box(self, Vector3(5, 0.45, 6), Vector3(1.5, 0.9, 1), Color(0.45, 0.3, 0.2))
	_make_key_item()
	var key := Pickup.new()
	key.item_id = &"key"
	key.position = Vector3(5, 1.2, 6)
	add_child(key)
	for i in 5:
		var coin := Pickup.new()
		coin.item_id = &"coin"
		coin.auto_pickup = true
		coin.position = Vector3(-6 + i * 1.5, 0.6, 8)
		add_child(coin)

	var player := PLAYER_SCENE.instantiate() as PlayerFPS
	add_child(player)
	player.teleport(Vector3(0, 0.1, 10), 0.0)
	_hud = PlayerHUD.new()
	add_child(_hud)
	_hud.connect_player(player)
	_inv_label.position = Vector2(12, 90)
	_hud.add_child(_inv_label)
	GameState.inventory.changed.connect(_update_inventory_label)
	_update_inventory_label()
	add_child(preload("res://ui/pause_menu.tscn").instantiate())
	DemoOverlay.set_help("Look at things and press E.  The house is locked - find the key on the table.  Walk into coins.")


## The key item is created at runtime to show you don't NEED a .tres file:
## ItemData is just a Resource, so ItemData.new() works fine.
func _make_key_item() -> void:
	if ItemDatabase.get_item(&"key"):
		return
	var key := ItemData.new()
	key.id = &"key"
	key.display_name = "Rusty Key"
	key.description = "Opens the house."
	key.color = Color(0.85, 0.7, 0.3)
	ItemDatabase.register(key)


func _update_inventory_label() -> void:
	var parts: Array[String] = []
	for i in GameState.inventory.size():
		var item := GameState.inventory.get_item_at(i)
		if item:
			parts.append("%s x%d" % [item.display_name, GameState.inventory.get_amount_at(i)])
	_inv_label.text = "Carrying: " + (", ".join(parts) if not parts.is_empty() else "nothing")
