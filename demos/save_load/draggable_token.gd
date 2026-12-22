class_name DraggableToken
extends Node2D
## A coloured circle you can drag with the mouse. Lives in the "persist" group
## and implements save_data()/load_data(), so SaveManager stores its position
## and colour automatically - no code in the save system knows about it.

@export var radius := 28.0
@export var color := Color.CORNFLOWER_BLUE

var _dragging := false
var _grab_offset := Vector2.ZERO


func _ready() -> void:
	add_to_group(SaveManager.PERSIST_GROUP)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color.WHITE if _dragging else Color(1, 1, 1, 0.4), 3.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed and get_global_mouse_position().distance_to(global_position) <= radius:
			_dragging = true
			_grab_offset = global_position - get_global_mouse_position()
			get_viewport().set_input_as_handled()
		elif not mb.pressed and _dragging:
			_dragging = false
		queue_redraw()
	elif event is InputEventMouseMotion and _dragging:
		global_position = get_global_mouse_position() + _grab_offset
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if get_global_mouse_position().distance_to(global_position) <= radius:
			color = Color.from_hsv(randf(), 0.6, 0.95)
			queue_redraw()


# --- "persist" contract -------------------------------------------------

func save_data() -> Dictionary:
	return {
		"position": SaveManager.vec2_to_json(position),
		"color": SaveManager.color_to_json(color),
	}


func load_data(data: Dictionary) -> void:
	position = SaveManager.json_to_vec2(data.get("position"))
	color = SaveManager.json_to_color(data.get("color", "ffffff"))
	queue_redraw()
