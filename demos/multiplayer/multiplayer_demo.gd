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

var _nodNameEdit := LineEdit.new()
var _nodAddress := LineEdit.new()
var _nodStatus := Label.new()
var _nodChatLog := RichTextLabel.new()
var _nodChatInput := LineEdit.new()
var _nodLobby := VBoxContainer.new()

@onready var nodPlayers: Node2D = $Players
@onready var nodSpawner: MultiplayerSpawner = $MultiplayerSpawner


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.13, 0.15, 0.13))
	for intIndex in 20:  # some floor markings so movement is visible
		var nodDot := LevelBuilder.make_rect_polygon(Vector2(6, 6), Color(1, 1, 1, 0.15))
		nodDot.position = Vector2((intIndex % 5) * 200 - 400, (intIndex / 5) * 200 - 300)
		add_child(nodDot)
	_build_ui()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void: _set_status("Connected as peer %d" % multiplayer.get_unique_id()))
	multiplayer.connection_failed.connect(func() -> void: _set_status("Connection failed"); _leave())
	multiplayer.server_disconnected.connect(func() -> void: _set_status("Server closed"); _leave())
	# Command-line shortcuts: godot <scene> -- --host   /   -- --join
	var strArgArray := OS.get_cmdline_user_args()
	if "--host" in strArgArray:
		_host()
	elif "--join" in strArgArray:
		_join()
	DemoOverlay.set_help("Host or join, then WASD to move. Enter to chat. Run a second copy to see sync.")


func _host() -> void:
	MPPlayer.strLocalName = _nodNameEdit.text
	var objPeer := ENetMultiplayerPeer.new()
	var intErr := objPeer.create_server(PORT, 8)
	if intErr != OK:
		_set_status("Can't host: %s (port %d in use?)" % [error_string(intErr), PORT])
		return
	multiplayer.multiplayer_peer = objPeer
	_set_status("Hosting on port %d - I am peer 1 (server)" % PORT)
	_add_player(1)  # the host is a player too
	_nodLobby.visible = false


func _join() -> void:
	MPPlayer.strLocalName = _nodNameEdit.text
	var objPeer := ENetMultiplayerPeer.new()
	var intErr := objPeer.create_client(_nodAddress.text, PORT)
	if intErr != OK:
		_set_status("Can't connect: %s" % error_string(intErr))
		return
	multiplayer.multiplayer_peer = objPeer
	_set_status("Connecting to %s:%d..." % [_nodAddress.text, PORT])
	_nodLobby.visible = false


func _leave() -> void:
	multiplayer.multiplayer_peer = null  # back to OfflineMultiplayerPeer
	for nodNode in nodPlayers.get_children():
		nodNode.queue_free()
	_nodLobby.visible = true


func _on_peer_connected(intId: int) -> void:
	_append_chat("[color=gray]peer %d joined[/color]" % intId)
	if multiplayer.is_server():
		_add_player(intId)


func _on_peer_disconnected(intId: int) -> void:
	_append_chat("[color=gray]peer %d left[/color]" % intId)
	if multiplayer.is_server():
		var nodNode := nodPlayers.get_node_or_null(str(intId))
		if nodNode:
			nodNode.queue_free()  # the spawner removes it on clients too


## Server only. The MultiplayerSpawner replicates the new child to all peers.
func _add_player(intId: int) -> void:
	var nodNode := PLAYER_SCENE.instantiate()
	nodNode.name = str(intId)
	nodNode.position = Vector2(randf_range(-200, 200), randf_range(-100, 100))
	nodPlayers.add_child(nodNode, true)


# --- chat ----------------------------------------------------------------

func _send_chat(strText: String) -> void:
	if strText.strip_edges() == "" or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	_receive_chat.rpc(_nodNameEdit.text, strText)
	_nodChatInput.clear()


## any_peer: clients may call it. call_local: also runs on the sender.
## reliable: guaranteed, ordered delivery (what you want for chat).
@rpc("any_peer", "call_local", "reliable")
func _receive_chat(strSenderName: String, strText: String) -> void:
	var intSenderId := multiplayer.get_remote_sender_id()
	_append_chat("[b]%s[/b] [color=gray](%d)[/color]: %s" % [strSenderName.xml_escape(), intSenderId, strText.xml_escape()])


func _append_chat(strText: String) -> void:
	_nodChatLog.append_text(strText + "\n")


func _set_status(strText: String) -> void:
	_nodStatus.text = strText
	print("[multiplayer] ", strText)


func _build_ui() -> void:
	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	_nodLobby.position = Vector2(20, 80)
	_nodLobby.custom_minimum_size.x = 300
	nodUi.add_child(_nodLobby)
	_nodNameEdit.text = "Player%d" % (randi() % 1000)
	_nodNameEdit.placeholder_text = "Your name"
	_nodLobby.add_child(_nodNameEdit)
	var nodHost := Button.new()
	nodHost.text = "Host (port %d)" % PORT
	nodHost.pressed.connect(_host)
	_nodLobby.add_child(nodHost)
	_nodAddress.text = "127.0.0.1"
	_nodLobby.add_child(_nodAddress)
	var nodJoin := Button.new()
	nodJoin.text = "Join"
	nodJoin.pressed.connect(_join)
	_nodLobby.add_child(nodJoin)
	_nodStatus.position = Vector2(20, 240)
	nodUi.add_child(_nodStatus)
	_nodChatLog.position = Vector2(20, 470)
	_nodChatLog.size = Vector2(420, 190)
	_nodChatLog.bbcode_enabled = true
	_nodChatLog.scroll_following = true
	_nodChatLog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodUi.add_child(_nodChatLog)
	_nodChatInput.position = Vector2(20, 665)
	_nodChatInput.size = Vector2(420, 32)
	_nodChatInput.placeholder_text = "Chat (Enter to send)"
	_nodChatInput.text_submitted.connect(_send_chat)
	nodUi.add_child(_nodChatInput)


func _exit_tree() -> void:
	multiplayer.multiplayer_peer = null  # close the socket when leaving the demo
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))
