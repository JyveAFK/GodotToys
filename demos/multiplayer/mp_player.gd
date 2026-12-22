class_name MPPlayer
extends CharacterBody2D
## Networked player. The server spawns one per peer (via MultiplayerSpawner),
## named after the peer id. Whoever's id matches is the *authority*: only it
## reads input and moves; MultiplayerSynchronizer copies position (and name,
## colour) to everyone else.

@export var player_name := "":
	set(v):
		player_name = v
		if is_node_ready():
			$NameLabel.text = v
@export var color := Color.WHITE:
	set(v):
		color = v
		if is_node_ready():
			$Body.color = v

const SPEED := 300.0

## Set by the lobby before connecting. Static = shared by all instances, so the
## avatar that gets spawned for us (by the server!) can still find our name.
static var local_name := ""


func _enter_tree() -> void:
	# Must happen before _ready so the synchronizer knows who owns it.
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	$NameLabel.text = player_name
	$Body.color = color
	if is_multiplayer_authority():
		# Our own avatar: pick name/colour; the synchronizer sends them out.
		player_name = local_name if local_name != "" else "Player %d" % name.to_int()
		color = Color.from_hsv(fmod(name.to_int() * 0.618, 1.0), 0.6, 0.95)
		$Camera2D.enabled = true
		$Camera2D.make_current()


func _physics_process(_delta: float) -> void:
	if not is_multiplayer_authority():
		return  # remote copies are moved by the synchronizer
	velocity = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") * SPEED
	move_and_slide()
