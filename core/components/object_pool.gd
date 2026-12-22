class_name ObjectPool
extends Node
## Reuses instances instead of creating/freeing them (bullets, particles,
## damage numbers). instantiate()+queue_free() every shot causes stutter.
##
##   @onready var nodPool: ObjectPool = $BulletPool   (resScene = bullet.tscn)
##   var nodBullet := nodPool.acquire()       # get an inactive instance
##   ...later, from the bullet...  nodPool.release(self)
##
## Pooled scenes can implement on_acquire()/on_release() to reset themselves.

@export var resScene: PackedScene
@export var intInitialSize := 20
@export var intMaxSize := 200  ## Hard cap, so a bug can't eat all memory.
## Where instances are parented. Empty = the current scene, so pooled objects
## move freely in world space instead of following this node.
@export var nodContainer: Node

var _nodFreeArray: Array[Node] = []
var _nodAllArray: Array[Node] = []
var _bolPrewarmed := false


func _ready() -> void:
	if nodContainer == null:
		nodContainer = get_tree().current_scene if get_tree().current_scene else self
	# Defer so the container has finished its own _ready.
	_prewarm.call_deferred()


func _prewarm() -> void:
	if _bolPrewarmed:
		return  # acquire() may already have done it
	_bolPrewarmed = true
	for intIndex in mini(intInitialSize, intMaxSize):
		_nodFreeArray.append(_create())


func acquire() -> Node:
	_prewarm()  # in case something asks before the deferred prewarm has run
	var nodNode: Node
	if not _nodFreeArray.is_empty():
		nodNode = _nodFreeArray.pop_back()
	elif _nodAllArray.size() < intMaxSize:
		nodNode = _create()
	else:
		return null  # pool exhausted
	_set_active(nodNode, true)
	if nodNode.has_method("on_acquire"):
		nodNode.on_acquire()
	return nodNode


func release(nodNode: Node) -> void:
	if nodNode in _nodFreeArray or nodNode.get_meta(&"pool_releasing", false):
		return
	nodNode.set_meta(&"pool_releasing", true)
	if nodNode.has_method("on_release"):
		nodNode.on_release()
	# Deferred: release is often called from a physics callback (a bullet hitting
	# something), and collision objects can't be disabled mid-callback.
	_finish_release.call_deferred(nodNode)


func _finish_release(nodNode: Node) -> void:
	_set_active(nodNode, false)
	nodNode.set_meta(&"pool_releasing", false)
	_nodFreeArray.append(nodNode)


func active_count() -> int:
	return _nodAllArray.size() - _nodFreeArray.size()


## The pool owns its instances: when it goes away, so do they (they may live
## under a different parent, so they wouldn't be freed automatically).
func _exit_tree() -> void:
	for nodNode in _nodAllArray:
		if is_instance_valid(nodNode):
			nodNode.queue_free()
	_nodAllArray.clear()
	_nodFreeArray.clear()


func _create() -> Node:
	var nodNode := resScene.instantiate()
	nodNode.set_meta(&"pool", self)  # lets the instance find its pool to release itself
	nodContainer.add_child(nodNode)
	_nodAllArray.append(nodNode)
	_set_active(nodNode, false)
	return nodNode


func _set_active(nodNode: Node, bolActive: bool) -> void:
	# PROCESS_MODE_DISABLED stops _process, _physics_process AND physics/collision.
	nodNode.process_mode = Node.PROCESS_MODE_INHERIT if bolActive else Node.PROCESS_MODE_DISABLED
	if nodNode is CanvasItem:
		(nodNode as CanvasItem).visible = bolActive
	elif nodNode is Node3D:
		(nodNode as Node3D).visible = bolActive
