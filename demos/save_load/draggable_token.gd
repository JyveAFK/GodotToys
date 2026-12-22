class_name DraggableToken
extends Node2D
## A coloured circle you can drag with the mouse. Lives in the "persist" group
## and implements save_data()/load_data(), so SaveManager stores its position
## and colour automatically - no code in the save system knows about it.

@export var fltRadius := 28.0
@export var colColor := Color.CORNFLOWER_BLUE

var _bolDragging := false
var _vc2GrabOffset := Vector2.ZERO


func _ready() -> void:
	add_to_group(SaveManager.PERSIST_GROUP)


func _draw() -> void:
	draw_circle(Vector2.ZERO, fltRadius, colColor)
	draw_arc(Vector2.ZERO, fltRadius, 0, TAU, 32, Color.WHITE if _bolDragging else Color(1, 1, 1, 0.4), 3.0)


func _unhandled_input(resEvent: InputEvent) -> void:
	if resEvent is InputEventMouseButton and (resEvent as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var resInputEventMouseButton := resEvent as InputEventMouseButton
		if resInputEventMouseButton.pressed and get_global_mouse_position().distance_to(global_position) <= fltRadius:
			_bolDragging = true
			_vc2GrabOffset = global_position - get_global_mouse_position()
			get_viewport().set_input_as_handled()
		elif not resInputEventMouseButton.pressed and _bolDragging:
			_bolDragging = false
		queue_redraw()
	elif resEvent is InputEventMouseMotion and _bolDragging:
		global_position = get_global_mouse_position() + _vc2GrabOffset
	elif resEvent is InputEventMouseButton and (resEvent as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and resEvent.pressed:
		if get_global_mouse_position().distance_to(global_position) <= fltRadius:
			colColor = Color.from_hsv(randf(), 0.6, 0.95)
			queue_redraw()


# --- "persist" contract -------------------------------------------------

func save_data() -> Dictionary:
	return {
		"position": SaveManager.vec2_to_json(position),
		"color": SaveManager.color_to_json(colColor),
	}


func load_data(dicData: Dictionary) -> void:
	position = SaveManager.json_to_vec2(dicData.get("position"))
	colColor = SaveManager.json_to_color(dicData.get("color", "ffffff"))
	queue_redraw()
