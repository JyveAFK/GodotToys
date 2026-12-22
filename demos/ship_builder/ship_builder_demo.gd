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

var ship: Node3D
var mounts: Array[MountPoint] = []     ## ship mounts + storage slots
var parts: Array[ShipPart] = []

var _dragging: ShipPart = null
var _drag_origin: MountPoint = null
var _snap_target: MountPoint = null
var _hovered: ShipPart = null

var _pivot := Node3D.new()
var _cam := Camera3D.new()
var _status := Label.new()
var _loadout_label := Label.new()
var _json_view := TextEdit.new()


func _ready() -> void:
	LevelBuilder.add_environment(self)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.18, 0.32, 0.45)
	water.roughness = 0.2
	LevelBuilder.add_floor(self, Vector2(400, 400), water)

	ship = SHIP_SCENE.instantiate()
	add_child(ship)
	for m in ship.get_node("Mounts").get_children():
		if m is MountPoint:
			mounts.append(m)
	_build_storage_rack(Vector3(9, 0, 0))
	_spawn_starting_parts()

	_pivot.position = Vector3(4, 1.5, 0)
	_pivot.rotation_degrees = Vector3(-40, 50, 0)
	add_child(_pivot)
	_cam.position.z = 19.0
	_pivot.add_child(_cam)
	_build_ui()
	loadout_changed.connect(_refresh_loadout_text)
	_refresh_loadout_text()
	DemoOverlay.set_help("LMB drag a part onto a ring: green = allowed, red = not.  Wheel while dragging: rotate.\nRMB drag: orbit camera  Wheel: zoom.  Save writes %s" % SAVE_PATH)


# --- setup ----------------------------------------------------------------

func _build_storage_rack(origin: Vector3) -> void:
	LevelBuilder.add_box(self, origin + Vector3(0, 0.25, 0), Vector3(5, 0.5, 13), Color(0.5, 0.45, 0.35))
	var rack := Node3D.new()
	rack.name = "StorageRack"
	add_child(rack)
	var i := 0
	for row in 6:
		for col in 2:
			var m := MountPoint.new()
			m.mount_id = StringName("storage_%d" % i)
			m.is_storage = true
			m.max_size = 2
			m.categories = PackedStringArray(["any"])
			m.position = origin + Vector3(-1.2 + col * 2.4, 0.5, -5.5 + row * 2.2)
			rack.add_child(m)
			mounts.append(m)
			i += 1


func _spawn_starting_parts() -> void:
	var counts := {}
	var storage := _storage_slots()
	for i in STARTING_PARTS.size():
		var t := STARTING_PARTS[i]
		counts[t] = counts.get(t, 0) + 1
		var p := ShipPart.new()
		p.part_type = t
		p.part_id = StringName("%s_%d" % [t, counts[t]])
		p.name = String(p.part_id)
		parts.append(p)
		storage[i].add_child(p)  # parent = mount
		storage[i].part = p
		p.mount = storage[i]


func _storage_slots() -> Array[MountPoint]:
	var out: Array[MountPoint] = []
	for m in mounts:
		if m.is_storage:
			out.append(m)
	return out


func _ship_mounts() -> Array[MountPoint]:
	var out: Array[MountPoint] = []
	for m in mounts:
		if not m.is_storage:
			out.append(m)
	return out


# --- input ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_try_pick(mb.position)
			elif _dragging:
				_drop()
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var dir := 1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			if _dragging:
				_dragging.yaw_deg = fmod(_dragging.yaw_deg + 45.0 * dir + 360.0, 360.0)
				_update_drag(mb.position)
			else:
				_cam.position.z = clampf(_cam.position.z - dir * 1.5, 6.0, 50.0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_pivot.rotation.y -= mm.relative.x * 0.005
			_pivot.rotation.x = clampf(_pivot.rotation.x - mm.relative.y * 0.005, -1.4, -0.05)
		elif _dragging:
			_update_drag(mm.position)
		else:
			_update_hover(mm.position)


func _ray(screen_pos: Vector2, mask: int) -> Dictionary:
	var from := _cam.project_ray_origin(screen_pos)
	var to := from + _cam.project_ray_normal(screen_pos) * 200.0
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(q)


func _part_at(screen_pos: Vector2) -> ShipPart:
	var hit := _ray(screen_pos, Layers.INTERACTABLE)
	if hit.is_empty():
		return null
	var n := hit.collider as Node
	while n and n is not ShipPart:
		n = n.get_parent()
	return n as ShipPart


func _update_hover(screen_pos: Vector2) -> void:
	var p := _part_at(screen_pos)
	if p == _hovered:
		return
	if _hovered:
		_hovered.set_highlight(false)
	_hovered = p
	if p:
		p.set_highlight(true)
		_status.text = "%s - %s, %s. Fits: %s" % [p.display_name(), p.get_category(), PartCatalog.size_name(p.get_size()), ", ".join(_fitting_mount_names(p))]


func _fitting_mount_names(p: ShipPart) -> PackedStringArray:
	var out := PackedStringArray()
	for m in _ship_mounts():
		if m.can_accept(p):
			out.append(String(m.mount_id))
	return out


# --- drag & drop ------------------------------------------------------------------

func _try_pick(screen_pos: Vector2) -> void:
	var p := _part_at(screen_pos)
	if p == null:
		return
	_dragging = p
	_drag_origin = p.mount
	p.set_pickable(false)
	p.set_highlight(true)
	# Detach from the mount but keep the world transform, so it doesn't jump.
	p.reparent(self)
	for m in mounts:
		if m == _drag_origin:
			m.set_state(MountPoint.State.VALID)
		else:
			m.set_state(MountPoint.State.VALID if _is_valid_target(p, m) else MountPoint.State.INVALID)
	_update_drag(screen_pos)


## A mount is a valid target if it accepts the part, and - if it's occupied -
## the occupant could go back to where the dragged part came from (a swap).
func _is_valid_target(p: ShipPart, m: MountPoint) -> bool:
	if not m.can_accept(p):
		return false
	if m.is_free() or m == _drag_origin:
		return true
	return _drag_origin != null and _drag_origin.can_accept(m.part)


func _update_drag(screen_pos: Vector2) -> void:
	var hit := _ray(screen_pos, Layers.WORLD)
	var point: Vector3
	if hit.is_empty():
		# Nothing under the mouse (sky): use a horizontal plane at deck height.
		var p: Variant = Plane(Vector3.UP, 2.0).intersects_ray(_cam.project_ray_origin(screen_pos), _cam.project_ray_normal(screen_pos))
		if p == null:
			return
		point = p
	else:
		point = hit.position
	# Nearest valid mount within the snap radius.
	var best: MountPoint = null
	var best_d := SNAP_RADIUS
	for m in mounts:
		var d := m.global_position.distance_to(point)
		if d < best_d and _is_valid_target(_dragging, m):
			best = m
			best_d = d
	if _snap_target and _snap_target != best:
		_snap_target.set_state(MountPoint.State.VALID)
	_snap_target = best
	if best:
		best.set_state(MountPoint.State.HOVER)
		_dragging.global_transform = _mounted_transform(best, _dragging)
		_status.text = "Drop %s on %s%s" % [_dragging.display_name(), best.mount_id,
			(" (swap with %s)" % best.part.display_name()) if best.part and best != _drag_origin else ""]
	else:
		_dragging.global_position = _dragging.global_position.lerp(point + Vector3.UP * 1.2, 0.5)
		_dragging.global_basis = Basis(Vector3.UP, deg_to_rad(_dragging.yaw_deg))
		_status.text = "Carrying %s - move onto a green ring" % _dragging.display_name()


func _mounted_transform(m: MountPoint, p: ShipPart) -> Transform3D:
	return m.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(p.yaw_deg)), Vector3.ZERO)


func _drop() -> void:
	var p := _dragging
	var target := _snap_target
	_dragging = null
	_snap_target = null
	p.set_pickable(true)
	p.set_highlight(false)
	if target == null or target == _drag_origin:
		attach(p, _drag_origin)
		_status.text = "Returned %s" % p.display_name()
	else:
		var displaced := target.part
		if displaced:
			attach(displaced, _drag_origin)  # swap
		attach(p, target)
		_status.text = "Mounted %s on %s" % [p.display_name(), target.mount_id]
		AudioManager.play_sfx(AudioManager.beep(660.0, 0.08))
	for m in mounts:
		m.set_state(MountPoint.State.IDLE)
	_drag_origin = null
	loadout_changed.emit()


## Puts a part on a mount (no rule checks - callers decide). Animated.
func attach(p: ShipPart, m: MountPoint, animate := true) -> void:
	if p.mount and p.mount.part == p:
		p.mount.part = null
	m.part = p
	p.mount = m
	if p.get_parent() != m:
		if p.get_parent():
			p.reparent(m)  # keeps the current world position...
		else:
			m.add_child(p)
	var target := Transform3D(Basis(Vector3.UP, deg_to_rad(p.yaw_deg)), Vector3.ZERO)
	if animate and is_inside_tree():
		# ...then animate the LOCAL transform into the slot.
		var t := p.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(p, "transform", target, 0.25)
	else:
		p.transform = target


# --- save / load -----------------------------------------------------------------

## The loadout as data: every ship mount -> the part on it (or null).
func get_loadout() -> Dictionary:
	var assigned := {}
	for m in _ship_mounts():
		if m.part:
			assigned[String(m.mount_id)] = {
				"part_id": String(m.part.part_id),
				"part_type": String(m.part.part_type),
				"yaw": m.part.yaw_deg,
			}
		else:
			assigned[String(m.mount_id)] = null
	return {
		"version": SAVE_VERSION,
		"ship": "frigate",
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"mounts": assigned,
	}


func save_loadout(path := SAVE_PATH) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(get_loadout(), "\t"))
	file.close()
	return OK


## Applies a saved loadout. Everything goes back to storage first, then each
## saved assignment is re-checked against the mount rules (the file could have
## been edited by hand). Returns a list of problems (empty = all good).
func load_loadout(path := SAVE_PATH) -> PackedStringArray:
	var problems := PackedStringArray()
	if not FileAccess.file_exists(path):
		problems.append("No saved loadout at %s" % path)
		return problems
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.has("mounts"):
		problems.append("Not a loadout file")
		return problems
	clear_ship(false)
	var by_id := {}
	for p in parts:
		by_id[String(p.part_id)] = p
	var by_mount := {}
	for m in _ship_mounts():
		by_mount[String(m.mount_id)] = m
	var saved: Dictionary = data["mounts"]
	for mount_id: String in saved:
		var entry: Variant = saved[mount_id]
		if entry == null:
			continue
		var m: MountPoint = by_mount.get(mount_id)
		var p: ShipPart = by_id.get(String(entry.get("part_id", "")))
		if m == null:
			problems.append("Unknown mount '%s'" % mount_id)
		elif p == null:
			problems.append("Unknown part '%s'" % entry.get("part_id"))
		elif not m.can_accept(p):
			problems.append("%s isn't allowed on %s" % [p.display_name(), mount_id])
		else:
			p.yaw_deg = float(entry.get("yaw", 0.0))
			attach(p, m)
	loadout_changed.emit()
	return problems


## Moves every ship part back into the storage rack.
func clear_ship(emit := true) -> void:
	var free_slots: Array[MountPoint] = []
	for m in _storage_slots():
		if m.is_free():
			free_slots.append(m)
	for m in _ship_mounts():
		if m.part:
			var p := m.part
			p.yaw_deg = 0.0
			attach(p, free_slots.pop_front())
	if emit:
		loadout_changed.emit()


# --- UI ------------------------------------------------------------------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 84)
	ui.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 330
	panel.add_child(v)
	var title := Label.new()
	title.text = "Ship loadout"
	title.add_theme_font_size_override("font_size", 22)
	v.add_child(title)
	v.add_child(_loadout_label)
	var row := HBoxContainer.new()
	v.add_child(row)
	for spec in [["Save", _on_save], ["Load", _on_load], ["Clear ship", func() -> void: clear_ship()]]:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[1])
		row.add_child(b)
	var show_file := CheckBox.new()
	show_file.text = "Show saved file"
	show_file.focus_mode = Control.FOCUS_NONE
	show_file.toggled.connect(func(on: bool) -> void:
		_json_view.visible = on
		_json_view.text = FileAccess.get_file_as_string(SAVE_PATH) if FileAccess.file_exists(SAVE_PATH) else "(not saved yet)")
	v.add_child(show_file)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 330
	_status.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	v.add_child(_status)
	_json_view.visible = false
	_json_view.editable = false
	_json_view.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_json_view.position = Vector2(-430, 84)
	_json_view.size = Vector2(420, 560)
	_json_view.add_theme_font_size_override("font_size", 12)
	ui.add_child(_json_view)


func _refresh_loadout_text() -> void:
	var lines := PackedStringArray()
	for m in _ship_mounts():
		lines.append("%-17s %s" % [m.mount_id, m.part.display_name() if m.part else "-"])
	_loadout_label.text = "\n".join(lines)


func _on_save() -> void:
	var err := save_loadout()
	_status.text = "Saved to %s (%s)" % [ProjectSettings.globalize_path(SAVE_PATH), error_string(err)]
	if _json_view.visible:
		_json_view.text = FileAccess.get_file_as_string(SAVE_PATH)


func _on_load() -> void:
	var problems := load_loadout()
	_status.text = "Loaded." if problems.is_empty() else "Loaded with problems:\n" + "\n".join(problems)
