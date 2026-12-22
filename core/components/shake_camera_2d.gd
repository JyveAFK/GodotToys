class_name ShakeCamera2D
extends Camera2D
## Camera2D with trauma-based screen shake (the "Squirrel Eiserloh" method).
##
##   camera.add_trauma(0.4)
##
## Trauma decays over time; shake strength is trauma^2 so small hits are subtle
## and big ones are violent. Noise gives smooth motion rather than jitter.

@export var decay := 1.5           ## trauma lost per second
@export var max_offset := Vector2(24, 16)
@export var max_roll := 0.08       ## radians
@export var noise_speed := 40.0

var trauma := 0.0
var _noise := FastNoiseLite.new()
var _time := 0.0


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 0.5


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	_time += delta * noise_speed
	trauma = maxf(trauma - decay * delta, 0.0)
	var shake := trauma * trauma
	offset = Vector2(
		max_offset.x * shake * _noise.get_noise_2d(_time, 0.0),
		max_offset.y * shake * _noise.get_noise_2d(0.0, _time))
	rotation = max_roll * shake * _noise.get_noise_2d(_time, _time)
