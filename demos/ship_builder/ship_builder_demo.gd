extends Node3D
## Ship loadout builder: drag parts (guns, engines, gadgets) between a storage
## rack and mount points on a ship. Mount points only accept certain parts.
## Save writes which part is on which mount to user://ship_loadout.json.
##
## How picking and dragging works:
##   1. Mouse down: ray from the camera (project_ray_origin/normal) against the
##      INTERACTABLE layer -> the ShipPart under the cursor.
##   2. Every valid mount lights green, invalid ones red (MountPoint.can_accept).
##   3. While dragging: a second ray against the WORLD layer (ship hull, floor)
##      gives a 3D point under the mouse. The part floats above it, and if a
##      valid mount is within SNAP_RADIUS the part snaps there as a preview.
##   4. Mouse up: drop on the snapped mount (swapping if it's taken), or fly
##      back to where it came from.
## Parts become CHILDREN of their mount (reparent), so moving the ship moves them.

signal loadout_changed

const SAVE_PATH := "user://ship_loadout.json"
const SAVE_VERSION := 1
const SNAP_RADIUS := 2.2
const SHIP_SCENE := preload("res://demos/ship_builder/ship.tscn")

## What's in the storage rack at the start.
const STARTING_PARTS: Array[StringName] = [
	&"cannon", &"cannon", &"twin_gun", &"twin_gun", &"missile_pod", &"heavy_turret",
	&"engine", &"engine", &"radar", &"shield_gen",
]

var nodShip: Node3D
var nodMountArray: Array[MountPoint] = []     ## ship mounts + storage slots
var nodPartArray: Array[ShipPart] = []

var _nodDragging: ShipPart = null
var _nodDragOrigin: MountPoint = null
var _nodSnapTarget: MountPoint = null
var _nodHovered: ShipPart = null

var _nodPivot := Node3D.new()
var _nodCam := Camera3D.new()
var _nodStatus := Label.new()
var _nodLoadoutLabel := Label.new()
var _nodJsonView := TextEdit.new()


func _ready() -> void:
	LevelBuilder.add_environment(self)
	var resWater := StandardMaterial3D.new()
	resWater.albedo_color = Color(0.18, 0.32, 0.45)
	resWater.roughness = 0.2
	LevelBuilder.add_floor(self, Vector2(400, 400), resWater)

	nodShip = SHIP_SCENE.instantiate()
	add_child(nodShip)
	for nodNode in nodShip.get_node("Mounts").get_children():
		if nodNode is MountPoint:
			nodMountArray.append(nodNode)
	_build_storage_rack(Vector3(9, 0, 0))
	_spawn_starting_parts()

	_nodPivot.position = Vector3(4, 1.5, 0)
	_nodPivot.rotation_degrees = Vector3(-40, 50, 0)
	add_child(_nodPivot)
	_nodCam.position.z = 19.0
	_nodPivot.add_child(_nodCam)
	_build_ui()
	loadout_changed.connect(_refresh_loadout_text)
	_refresh_loadout_text()
	DemoOverlay.set_help("LMB drag a part onto a ring: green = allowed, red = not.  Wheel while dragging: rotate.\nRMB drag: orbit camera  Wheel: zoom.  Save writes %s" % SAVE_PATH)


# --- setup ----------------------------------------------------------------

func _build_storage_rack(vc3Origin: Vector3) -> void:
	LevelBuilder.add_box(self, vc3Origin + Vector3(0, 0.25, 0), Vector3(5, 0.5, 13), Color(0.5, 0.45, 0.35))
	var nodRack := Node3D.new()
	nodRack.name = "StorageRack"
	add_child(nodRack)
	var intIndex := 0
	for intRow in 6:
		for intCol in 2:
			var nodMountPoint := MountPoint.new()
			nodMountPoint.strMountId = StringName("storage_%d" % intIndex)
			nodMountPoint.bolIsStorage = true
			nodMountPoint.intMaxSize = 2
			nodMountPoint.strCategoryArray = PackedStringArray(["any"])
			nodMountPoint.position = vc3Origin + Vector3(-1.2 + intCol * 2.4, 0.5, -5.5 + intRow * 2.2)
			nodRack.add_child(nodMountPoint)
			nodMountArray.append(nodMountPoint)
			intIndex += 1


func _spawn_starting_parts() -> void:
	var dicCounts := {}
	var nodStorageArray := _storage_slots()
	for intIndex in STARTING_PARTS.size():
		var strPartType := STARTING_PARTS[intIndex]
		dicCounts[strPartType] = dicCounts.get(strPartType, 0) + 1
		var nodShipPart := ShipPart.new()
		nodShipPart.strPartType = strPartType
		nodShipPart.strPartId = StringName("%s_%d" % [strPartType, dicCounts[strPartType]])
		nodShipPart.name = String(nodShipPart.strPartId)
		nodPartArray.append(nodShipPart)
		nodStorageArray[intIndex].add_child(nodShipPart)  # parent = mount
		nodStorageArray[intIndex].nodPart = nodShipPart
		nodShipPart.nodMount = nodStorageArray[intIndex]


func _storage_slots() -> Array[MountPoint]:
	var nodOutArray: Array[MountPoint] = []
	for nodMountPoint in nodMountArray:
		if nodMountPoint.bolIsStorage:
			nodOutArray.append(nodMountPoint)
	return nodOutArray


func _ship_mounts() -> Array[MountPoint]:
	var nodOutArray: Array[MountPoint] = []
	for nodMountPoint in nodMountArray:
		if not nodMountPoint.bolIsStorage:
			nodOutArray.append(nodMountPoint)
	return nodOutArray


# --- input ------------------------------------------------------------------

func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseButton:
		var resInputEventMouseButton := resEvent as InputEventMouseButton
		if resInputEventMouseButton.button_index == MOUSE_BUTTON_LEFT:
			if resInputEventMouseButton.pressed:
				_try_pick(resInputEventMouseButton.position)
			elif _nodDragging:
				_drop()
		elif resInputEventMouseButton.pressed and resInputEventMouseButton.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var fltDir := 1.0 if resInputEventMouseButton.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			if _nodDragging:
				_nodDragging.fltYawDeg = fmod(_nodDragging.fltYawDeg + 45.0 * fltDir + 360.0, 360.0)
				_update_drag(resInputEventMouseButton.position)
			else:
				_nodCam.position.z = clampf(_nodCam.position.z - fltDir * 1.5, 6.0, 50.0)
	elif resEvent is InputEventMouseMotion:
		var resInputEventMouseMotion := resEvent as InputEventMouseMotion
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_nodPivot.rotation.y -= resInputEventMouseMotion.relative.x * 0.005
			_nodPivot.rotation.x = clampf(_nodPivot.rotation.x - resInputEventMouseMotion.relative.y * 0.005, -1.4, -0.05)
		elif _nodDragging:
			_update_drag(resInputEventMouseMotion.position)
		else:
			_update_hover(resInputEventMouseMotion.position)


func _ray(vc2ScreenPos: Vector2, intMask: int) -> Dictionary:
	var vc3From := _nodCam.project_ray_origin(vc2ScreenPos)
	var vc3To := vc3From + _nodCam.project_ray_normal(vc2ScreenPos) * 200.0
	var objPhysicsRayQueryParameters3D := PhysicsRayQueryParameters3D.create(vc3From, vc3To, intMask)
	objPhysicsRayQueryParameters3D.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(objPhysicsRayQueryParameters3D)


func _part_at(vc2ScreenPos: Vector2) -> ShipPart:
	var dicHit := _ray(vc2ScreenPos, Layers.INTERACTABLE)
	if dicHit.is_empty():
		return null
	var nodNode := dicHit.collider as Node
	while nodNode and nodNode is not ShipPart:
		nodNode = nodNode.get_parent()
	return nodNode as ShipPart


func _update_hover(vc2ScreenPos: Vector2) -> void:
	var nodShipPart := _part_at(vc2ScreenPos)
	if nodShipPart == _nodHovered:
		return
	if _nodHovered:
		_nodHovered.set_highlight(false)
	_nodHovered = nodShipPart
	if nodShipPart:
		nodShipPart.set_highlight(true)
		_nodStatus.text = "%s - %s, %s. Fits: %s" % [nodShipPart.display_name(), nodShipPart.get_category(), PartCatalog.size_name(nodShipPart.get_size()), ", ".join(_fitting_mount_names(nodShipPart))]


func _fitting_mount_names(nodShipPart: ShipPart) -> PackedStringArray:
	var strOutArray := PackedStringArray()
	for nodMountPoint in _ship_mounts():
		if nodMountPoint.can_accept(nodShipPart):
			strOutArray.append(String(nodMountPoint.strMountId))
	return strOutArray


# --- drag & drop ------------------------------------------------------------------

func _try_pick(vc2ScreenPos: Vector2) -> void:
	var nodShipPart := _part_at(vc2ScreenPos)
	if nodShipPart == null:
		return
	_nodDragging = nodShipPart
	_nodDragOrigin = nodShipPart.nodMount
	nodShipPart.set_pickable(false)
	nodShipPart.set_highlight(true)
	# Detach from the mount but keep the world transform, so it doesn't jump.
	nodShipPart.reparent(self)
	for nodMountPoint in nodMountArray:
		if nodMountPoint == _nodDragOrigin:
			nodMountPoint.set_state(MountPoint.State.VALID)
		else:
			nodMountPoint.set_state(MountPoint.State.VALID if _is_valid_target(nodShipPart, nodMountPoint) else MountPoint.State.INVALID)
	_update_drag(vc2ScreenPos)


## A mount is a valid target if it accepts the part, and - if it's occupied -
## the occupant could go back to where the dragged part came from (a swap).
func _is_valid_target(nodShipPart: ShipPart, nodMountPoint: MountPoint) -> bool:
	if not nodMountPoint.can_accept(nodShipPart):
		return false
	if nodMountPoint.is_free() or nodMountPoint == _nodDragOrigin:
		return true
	return _nodDragOrigin != null and _nodDragOrigin.can_accept(nodMountPoint.nodPart)


func _update_drag(vc2ScreenPos: Vector2) -> void:
	var dicHit := _ray(vc2ScreenPos, Layers.WORLD)
	var vc3Point: Vector3
	if dicHit.is_empty():
		# Nothing under the mouse (sky): use a horizontal plane at deck height.
		var objObject: Variant = Plane(Vector3.UP, 2.0).intersects_ray(_nodCam.project_ray_origin(vc2ScreenPos), _nodCam.project_ray_normal(vc2ScreenPos))
		if objObject == null:
			return
		vc3Point = objObject
	else:
		vc3Point = dicHit.position
	# Nearest valid mount within the snap radius.
	var nodBest: MountPoint = null
	var fltBestD := SNAP_RADIUS
	for nodMountPoint in nodMountArray:
		var fltDistance := nodMountPoint.global_position.distance_to(vc3Point)
		if fltDistance < fltBestD and _is_valid_target(_nodDragging, nodMountPoint):
			nodBest = nodMountPoint
			fltBestD = fltDistance
	if _nodSnapTarget and _nodSnapTarget != nodBest:
		_nodSnapTarget.set_state(MountPoint.State.VALID)
	_nodSnapTarget = nodBest
	if nodBest:
		nodBest.set_state(MountPoint.State.HOVER)
		_nodDragging.global_transform = _mounted_transform(nodBest, _nodDragging)
		_nodStatus.text = "Drop %s on %s%s" % [_nodDragging.display_name(), nodBest.strMountId,
			(" (swap with %s)" % nodBest.nodPart.display_name()) if nodBest.nodPart and nodBest != _nodDragOrigin else ""]
	else:
		_nodDragging.global_position = _nodDragging.global_position.lerp(vc3Point + Vector3.UP * 1.2, 0.5)
		_nodDragging.global_basis = Basis(Vector3.UP, deg_to_rad(_nodDragging.fltYawDeg))
		_nodStatus.text = "Carrying %s - move onto a green ring" % _nodDragging.display_name()


func _mounted_transform(nodMountPoint: MountPoint, nodShipPart: ShipPart) -> Transform3D:
	return nodMountPoint.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(nodShipPart.fltYawDeg)), Vector3.ZERO)


func _drop() -> void:
	var nodShipPart := _nodDragging
	var nodTarget := _nodSnapTarget
	_nodDragging = null
	_nodSnapTarget = null
	nodShipPart.set_pickable(true)
	nodShipPart.set_highlight(false)
	if nodTarget == null or nodTarget == _nodDragOrigin:
		attach(nodShipPart, _nodDragOrigin)
		_nodStatus.text = "Returned %s" % nodShipPart.display_name()
	else:
		var nodDisplaced := nodTarget.nodPart
		if nodDisplaced:
			attach(nodDisplaced, _nodDragOrigin)  # swap
		attach(nodShipPart, nodTarget)
		_nodStatus.text = "Mounted %s on %s" % [nodShipPart.display_name(), nodTarget.strMountId]
		AudioManager.play_sfx(AudioManager.beep(660.0, 0.08))
	for nodMountPoint in nodMountArray:
		nodMountPoint.set_state(MountPoint.State.IDLE)
	_nodDragOrigin = null
	loadout_changed.emit()


## Puts a part on a mount (no rule checks - callers decide). Animated.
func attach(nodShipPart: ShipPart, nodMountPoint: MountPoint, bolAnimate := true) -> void:
	if nodShipPart.nodMount and nodShipPart.nodMount.nodPart == nodShipPart:
		nodShipPart.nodMount.nodPart = null
	nodMountPoint.nodPart = nodShipPart
	nodShipPart.nodMount = nodMountPoint
	if nodShipPart.get_parent() != nodMountPoint:
		if nodShipPart.get_parent():
			nodShipPart.reparent(nodMountPoint)  # keeps the current world position...
		else:
			nodMountPoint.add_child(nodShipPart)
	var trnTarget := Transform3D(Basis(Vector3.UP, deg_to_rad(nodShipPart.fltYawDeg)), Vector3.ZERO)
	if bolAnimate and is_inside_tree():
		# ...then animate the LOCAL transform into the slot.
		var objTween := nodShipPart.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		objTween.tween_property(nodShipPart, "transform", trnTarget, 0.25)
	else:
		nodShipPart.transform = trnTarget


# --- save / load -----------------------------------------------------------------

## The loadout as data: every ship mount -> the part on it (or null).
func get_loadout() -> Dictionary:
	var dicAssigned := {}
	for nodMountPoint in _ship_mounts():
		if nodMountPoint.nodPart:
			dicAssigned[String(nodMountPoint.strMountId)] = {
				"part_id": String(nodMountPoint.nodPart.strPartId),
				"part_type": String(nodMountPoint.nodPart.strPartType),
				"yaw": nodMountPoint.nodPart.fltYawDeg,
			}
		else:
			dicAssigned[String(nodMountPoint.strMountId)] = null
	return {
		"version": SAVE_VERSION,
		"ship": "frigate",
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"mounts": dicAssigned,
	}


func save_loadout(strPath := SAVE_PATH) -> Error:
	var objFile := FileAccess.open(strPath, FileAccess.WRITE)
	if objFile == null:
		return FileAccess.get_open_error()
	objFile.store_string(JSON.stringify(get_loadout(), "\t"))
	objFile.close()
	return OK


## Applies a saved loadout. Everything goes back to storage first, then each
## saved assignment is re-checked against the mount rules (the file could have
## been edited by hand). Returns a list of problems (empty = all good).
func load_loadout(strPath := SAVE_PATH) -> PackedStringArray:
	var strProblemArray := PackedStringArray()
	if not FileAccess.file_exists(strPath):
		strProblemArray.append("No saved loadout at %s" % strPath)
		return strProblemArray
	var objData: Variant = JSON.parse_string(FileAccess.get_file_as_string(strPath))
	if not objData is Dictionary or not objData.has("mounts"):
		strProblemArray.append("Not a loadout file")
		return strProblemArray
	clear_ship(false)
	var dicById := {}
	for nodShipPart in nodPartArray:
		dicById[String(nodShipPart.strPartId)] = nodShipPart
	var dicByMount := {}
	for nodMountPoint in _ship_mounts():
		dicByMount[String(nodMountPoint.strMountId)] = nodMountPoint
	var dicSaved: Dictionary = objData["mounts"]
	for strMountId: String in dicSaved:
		var objEntry: Variant = dicSaved[strMountId]
		if objEntry == null:
			continue
		var nodMountPoint: MountPoint = dicByMount.get(strMountId)
		var nodShipPart: ShipPart = dicById.get(String(objEntry.get("part_id", "")))
		if nodMountPoint == null:
			strProblemArray.append("Unknown mount '%s'" % strMountId)
		elif nodShipPart == null:
			strProblemArray.append("Unknown part '%s'" % objEntry.get("part_id"))
		elif not nodMountPoint.can_accept(nodShipPart):
			strProblemArray.append("%s isn't allowed on %s" % [nodShipPart.display_name(), strMountId])
		else:
			nodShipPart.fltYawDeg = float(objEntry.get("yaw", 0.0))
			attach(nodShipPart, nodMountPoint)
	loadout_changed.emit()
	return strProblemArray


## Moves every ship part back into the storage rack.
func clear_ship(bolEmit := true) -> void:
	var nodFreeSlotArray: Array[MountPoint] = []
	for nodMountPoint in _storage_slots():
		if nodMountPoint.is_free():
			nodFreeSlotArray.append(nodMountPoint)
	for nodMountPoint in _ship_mounts():
		if nodMountPoint.nodPart:
			var nodShipPart := nodMountPoint.nodPart
			nodShipPart.fltYawDeg = 0.0
			attach(nodShipPart, nodFreeSlotArray.pop_front())
	if bolEmit:
		loadout_changed.emit()


# --- UI ------------------------------------------------------------------

func _build_ui() -> void:
	var nodUi := CanvasLayer.new()
	add_child(nodUi)
	var nodPanel := PanelContainer.new()
	nodPanel.position = Vector2(12, 84)
	nodUi.add_child(nodPanel)
	var nodVBoxContainer := VBoxContainer.new()
	nodVBoxContainer.custom_minimum_size.x = 330
	nodPanel.add_child(nodVBoxContainer)
	var nodTitle := Label.new()
	nodTitle.text = "Ship loadout"
	nodTitle.add_theme_font_size_override("font_size", 22)
	nodVBoxContainer.add_child(nodTitle)
	nodVBoxContainer.add_child(_nodLoadoutLabel)
	var nodRow := HBoxContainer.new()
	nodVBoxContainer.add_child(nodRow)
	for objSpecArray: Array in [["Save", _on_save], ["Load", _on_load], ["Clear ship", func() -> void: clear_ship()]]:
		var nodButton := Button.new()
		nodButton.text = objSpecArray[0]
		nodButton.focus_mode = Control.FOCUS_NONE
		nodButton.pressed.connect(objSpecArray[1])
		nodRow.add_child(nodButton)
	var nodShowFile := CheckBox.new()
	nodShowFile.text = "Show saved file"
	nodShowFile.focus_mode = Control.FOCUS_NONE
	nodShowFile.toggled.connect(func(bolOn: bool) -> void:
		_nodJsonView.visible = bolOn
		_nodJsonView.text = FileAccess.get_file_as_string(SAVE_PATH) if FileAccess.file_exists(SAVE_PATH) else "(not saved yet)")
	nodVBoxContainer.add_child(nodShowFile)
	_nodStatus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nodStatus.custom_minimum_size.x = 330
	_nodStatus.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	nodVBoxContainer.add_child(_nodStatus)
	_nodJsonView.visible = false
	_nodJsonView.editable = false
	_nodJsonView.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_nodJsonView.position = Vector2(-430, 84)
	_nodJsonView.size = Vector2(420, 560)
	_nodJsonView.add_theme_font_size_override("font_size", 12)
	nodUi.add_child(_nodJsonView)


func _refresh_loadout_text() -> void:
	var strLineArray := PackedStringArray()
	for nodMountPoint in _ship_mounts():
		strLineArray.append("%-17s %s" % [nodMountPoint.strMountId, nodMountPoint.nodPart.display_name() if nodMountPoint.nodPart else "-"])
	_nodLoadoutLabel.text = "\n".join(strLineArray)


func _on_save() -> void:
	var intErr := save_loadout()
	_nodStatus.text = "Saved to %s (%s)" % [ProjectSettings.globalize_path(SAVE_PATH), error_string(intErr)]
	if _nodJsonView.visible:
		_nodJsonView.text = FileAccess.get_file_as_string(SAVE_PATH)


func _on_load() -> void:
	var strProblemArray := load_loadout()
	_nodStatus.text = "Loaded." if strProblemArray.is_empty() else "Loaded with problems:\n" + "\n".join(strProblemArray)
