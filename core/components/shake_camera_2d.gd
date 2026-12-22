class_name ShakeCamera2D
extends Camera2D
## Camera2D with trauma-based screen shake (the "Squirrel Eiserloh" method).
##
##   camera.add_trauma(0.4)
##
## Trauma decays over time; shake strength is trauma^2 so small hits are subtle
## and big ones are violent. Noise gives smooth motion rather than jitter.

@export var fltDecay := 1.5           ## trauma lost per second
@export var vc2MaxOffset := Vector2(24, 16)
@export var fltMaxRoll := 0.08       ## radians
@export var fltNoiseSpeed := 40.0

var fltTrauma := 0.0
var _resNoise := FastNoiseLite.new()
var _fltTime := 0.0


func _ready() -> void:
	_resNoise.seed = randi()
	_resNoise.frequency = 0.5


func add_trauma(fltAmount: float) -> void:
	fltTrauma = clampf(fltTrauma + fltAmount, 0.0, 1.0)


func _process(fltDelta: float) -> void:
	_fltTime += fltDelta * fltNoiseSpeed
	fltTrauma = maxf(fltTrauma - fltDecay * fltDelta, 0.0)
	var fltShake := fltTrauma * fltTrauma
	offset = Vector2(
		vc2MaxOffset.x * fltShake * _resNoise.get_noise_2d(_fltTime, 0.0),
		vc2MaxOffset.y * fltShake * _resNoise.get_noise_2d(0.0, _fltTime))
	rotation = fltMaxRoll * fltShake * _resNoise.get_noise_2d(_fltTime, _fltTime)
