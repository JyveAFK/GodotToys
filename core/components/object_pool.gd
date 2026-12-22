class_name ObjectPool
extends Node
## Reuses instances instead of creating/freeing them (bullets, particles,
## damage numbers). instantiate()+queue_free() every shot causes stutter.
##
##   @onready var pool: ObjectPool = $BulletPool   (scene = bullet.tscn)
##   var b := pool.acquire()       # get an inactive instance
##   ...later, from the bullet...  pool.release(self)
##
## Pooled scenes can implement on_acquire()/on_release() to reset themselves.

@export var scene: PackedScene
@export var initial_size := 20
@export var max_size := 200  ## Hard cap, so a bug can't eat all memory.
## Where instances are parented. Empty = the current scene, so pooled objects
## move freely in world space instead of following this node.
@export var container: Node

var _free: Array[Node] = []
var _all: Array[Node] = []
var _prewarmed := false


func _ready() -> void:
	if container == null:
		container = get_tree().current_scene if get_tree().current_scene else self
	# Defer so the container has finished its own _ready.
	_prewarm.call_deferred()


func _prewarm() -> void:
	if _prewarmed:
		return  # acquire() may already have done it
	_prewarmed = true
	for i in mini(initial_size, max_size):
		_free.append(_create())


func acquire() -> Node:
	_prewarm()  # in case something asks before the deferred prewarm has run
	var node: Node
	if not _free.is_empty():
		node = _free.pop_back()
	elif _all.size() < max_size:
		node = _create()
	else:
		return null  # pool exhausted
	_set_active(node, true)
	if node.has_method("on_acquire"):
		node.on_acquire()
	return node


func release(node: Node) -> void:
	if node in _free or node.get_meta(&"pool_releasing", false):
		return
	node.set_meta(&"pool_releasing", true)
	if node.has_method("on_release"):
		node.on_release()
	# Deferred: release is often called from a physics callback (a bullet hitting
	# something), and collision objects can't be disabled mid-callback.
	_finish_release.call_deferred(node)


func _finish_release(node: Node) -> void:
	_set_active(node, false)
	node.set_meta(&"pool_releasing", false)
	_free.append(node)


func active_count() -> int:
	return _all.size() - _free.size()


## The pool owns its instances: when it goes away, so do they (they may live
## under a different parent, so they wouldn't be freed automatically).
func _exit_tree() -> void:
	for node in _all:
		if is_instance_valid(node):
			node.queue_free()
	_all.clear()
	_free.clear()


func _create() -> Node:
	var node := scene.instantiate()
	node.set_meta(&"pool", self)  # lets the instance find its pool to release itself
	container.add_child(node)
	_all.append(node)
	_set_active(node, false)
	return node


func _set_active(node: Node, active: bool) -> void:
	# PROCESS_MODE_DISABLED stops _process, _physics_process AND physics/collision.
	node.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if node is CanvasItem:
		(node as CanvasItem).visible = active
	elif node is Node3D:
		(node as Node3D).visible = active
