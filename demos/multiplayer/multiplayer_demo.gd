extends Node2D
## High-level multiplayer with ENet.
##
## Topology: one peer hosts (server, id 1), others join. Concepts shown:
##   * ENetMultiplayerPeer.create_server / create_client, multiplayer.multiplayer_peer
##   * multiplayer.peer_connected / peer_disconnected / connected_to_server signals
##   * MultiplayerSpawner: the server adds a node under Players and it appears
##     on every client automatically (the scene must be in its spawnable list)
##   * MultiplayerSynchronizer (in mp_player.tscn): replicates properties
##   * @rpc functions for chat, with get_remote_sender_id()
##
## Test locally: run two copies of the game (Debug > Customize Run Instances
## in the editor, or `godot -- --host` and `godot -- --join`), host in one,
## join 127.0.0.1 in the other.

const PORT := 7777
const PLAYER_SCENE := preload("res://demos/multiplayer/mp_player.tscn")

var _name_edit := LineEdit.new()
var _address := LineEdit.new()
var _status := Label.new()
var _chat_log := RichTextLabel.new()
var _chat_input := LineEdit.new()
var _lobby := VBoxContainer.new()

@onready var players: Node2D = $Players
@onready var spawner: MultiplayerSpawner = $MultiplayerSpawner


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.13, 0.15, 0.13))
	for i in 20:  # some floor markings so movement is visible
		var dot := LevelBuilder.make_rect_polygon(Vector2(6, 6), Color(1, 1, 1, 0.15))
		dot.position = Vector2((i % 5) * 200 - 400, (i / 5) * 200 - 300)
		add_child(dot)
	_build_ui()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void: _set_status("Connected as peer %d" % multiplayer.get_unique_id()))
	multiplayer.connection_failed.connect(func() -> void: _set_status("Connection failed"); _leave())
	multiplayer.server_disconnected.connect(func() -> void: _set_status("Server closed"); _leave())
	# Command-line shortcuts: godot <scene> -- --host   /   -- --join
	var args := OS.get_cmdline_user_args()
	if "--host" in args:
		_host()
	elif "--join" in args:
		_join()
	DemoOverlay.set_help("Host or join, then WASD to move. Enter to chat. Run a second copy to see sync.")


func _host() -> void:
	MPPlayer.local_name = _name_edit.text
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 8)
	if err != OK:
		_set_status("Can't host: %s (port %d in use?)" % [error_string(err), PORT])
		return
	multiplayer.multiplayer_peer = peer
	_set_status("Hosting on port %d - I am peer 1 (server)" % PORT)
	_add_player(1)  # the host is a player too
	_lobby.visible = false


func _join() -> void:
	MPPlayer.local_name = _name_edit.text
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(_address.text, PORT)
	if err != OK:
		_set_status("Can't connect: %s" % error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	_set_status("Connecting to %s:%d..." % [_address.text, PORT])
	_lobby.visible = false


func _leave() -> void:
	multiplayer.multiplayer_peer = null  # back to OfflineMultiplayerPeer
	for p in players.get_children():
		p.queue_free()
	_lobby.visible = true


func _on_peer_connected(id: int) -> void:
	_append_chat("[color=gray]peer %d joined[/color]" % id)
	if multiplayer.is_server():
		_add_player(id)


func _on_peer_disconnected(id: int) -> void:
	_append_chat("[color=gray]peer %d left[/color]" % id)
	if multiplayer.is_server():
		var p := players.get_node_or_null(str(id))
		if p:
			p.queue_free()  # the spawner removes it on clients too


## Server only. The MultiplayerSpawner replicates the new child to all peers.
func _add_player(id: int) -> void:
	var p := PLAYER_SCENE.instantiate()
	p.name = str(id)
	p.position = Vector2(randf_range(-200, 200), randf_range(-100, 100))
	players.add_child(p, true)


# --- chat ----------------------------------------------------------------

func _send_chat(text: String) -> void:
	if text.strip_edges() == "" or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	_receive_chat.rpc(_name_edit.text, text)
	_chat_input.clear()


## any_peer: clients may call it. call_local: also runs on the sender.
## reliable: guaranteed, ordered delivery (what you want for chat).
@rpc("any_peer", "call_local", "reliable")
func _receive_chat(sender_name: String, text: String) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	_append_chat("[b]%s[/b] [color=gray](%d)[/color]: %s" % [sender_name.xml_escape(), sender_id, text.xml_escape()])


func _append_chat(text: String) -> void:
	_chat_log.append_text(text + "\n")


func _set_status(text: String) -> void:
	_status.text = text
	print("[multiplayer] ", text)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_lobby.position = Vector2(20, 80)
	_lobby.custom_minimum_size.x = 300
	ui.add_child(_lobby)
	_name_edit.text = "Player%d" % (randi() % 1000)
	_name_edit.placeholder_text = "Your name"
	_lobby.add_child(_name_edit)
	var host := Button.new()
	host.text = "Host (port %d)" % PORT
	host.pressed.connect(_host)
	_lobby.add_child(host)
	_address.text = "127.0.0.1"
	_lobby.add_child(_address)
	var join := Button.new()
	join.text = "Join"
	join.pressed.connect(_join)
	_lobby.add_child(join)
	_status.position = Vector2(20, 240)
	ui.add_child(_status)
	_chat_log.position = Vector2(20, 470)
	_chat_log.size = Vector2(420, 190)
	_chat_log.bbcode_enabled = true
	_chat_log.scroll_following = true
	_chat_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_chat_log)
	_chat_input.position = Vector2(20, 665)
	_chat_input.size = Vector2(420, 32)
	_chat_input.placeholder_text = "Chat (Enter to send)"
	_chat_input.text_submitted.connect(_send_chat)
	ui.add_child(_chat_input)


func _exit_tree() -> void:
	multiplayer.multiplayer_peer = null  # close the socket when leaving the demo
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))
