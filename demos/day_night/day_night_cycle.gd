class_name DayNightCycle
extends Node
## Reusable day/night controller. Point it at a DirectionalLight3D and a
## WorldEnvironment that uses a ProceduralSkyMaterial.
##
##   fltTimeOfDay: 0..24 hours. 6 = sunrise, 12 = noon, 18 = sunset.
##   Sun pitch follows the time; colours/energy are sampled from Gradients /
##   Curves, which you could also author in the Inspector (@export them).
##   Emits signals other systems hook into (lamps, NPC schedules, shops).

signal hour_changed(hour: int)
signal day_started
signal night_started

@export var nodSun: DirectionalLight3D
@export var nodWorldEnvironment: WorldEnvironment
@export_range(0.0, 24.0) var fltTimeOfDay := 8.0
@export var fltDayLengthSeconds := 120.0  ## real seconds per in-game day
@export var fltTimeScale := 1.0
@export var bolPaused := false

var bolIsDay := true
var _intLastHour := -1

# Colours across the day, keyed by time/24.
var resSkyTop := _gradient([0.0, 0.22, 0.3, 0.5, 0.72, 0.8, 1.0], [
	Color(0.02, 0.02, 0.06), Color(0.1, 0.12, 0.3), Color(0.3, 0.5, 0.85), Color(0.25, 0.5, 0.9),
	Color(0.3, 0.4, 0.75), Color(0.08, 0.06, 0.2), Color(0.02, 0.02, 0.06)])
var resSkyHorizon := _gradient([0.0, 0.22, 0.27, 0.5, 0.73, 0.78, 1.0], [
	Color(0.03, 0.03, 0.08), Color(0.9, 0.45, 0.25), Color(0.75, 0.8, 0.9), Color(0.7, 0.8, 0.9),
	Color(0.95, 0.5, 0.25), Color(0.1, 0.06, 0.15), Color(0.03, 0.03, 0.08)])
var resSunColor := _gradient([0.0, 0.25, 0.35, 0.5, 0.65, 0.75, 1.0], [
	Color(0.3, 0.35, 0.6), Color(1.0, 0.5, 0.3), Color(1, 0.9, 0.75), Color(1, 0.98, 0.92),
	Color(1, 0.85, 0.7), Color(1.0, 0.45, 0.25), Color(0.3, 0.35, 0.6)])


static func _gradient(objOffsetArray: Array, objColorArray: Array) -> Gradient:
	var resGradient := Gradient.new()
	resGradient.offsets = PackedFloat32Array(objOffsetArray)
	resGradient.colors = PackedColorArray(objColorArray)
	return resGradient


func _process(fltDelta: float) -> void:
	if not bolPaused:
		fltTimeOfDay = fmod(fltTimeOfDay + fltDelta * fltTimeScale * 24.0 / fltDayLengthSeconds, 24.0)
	apply()


func apply() -> void:
	var fltDayFraction := fltTimeOfDay / 24.0
	# angle: 0 at noon, -PI/2 at sunrise (6h), +PI/2 at sunset (18h), PI at midnight.
	# A DirectionalLight3D shines along its -Z, so rotation.x = -90° is straight
	# down (noon) and 0/-180° are the two horizons.
	var fltAngle := (fltDayFraction - 0.5) * TAU
	var fltElevation := cos(fltAngle)  # 1 at noon, 0 at the horizon, -1 at midnight
	if nodSun:
		nodSun.rotation = Vector3(fltAngle - PI / 2.0, deg_to_rad(-35.0), 0.0)
		nodSun.light_color = resSunColor.sample(fltDayFraction)
		nodSun.light_energy = clampf(fltElevation * 1.6 + 0.1, 0.0, 1.4)
		nodSun.shadow_enabled = fltElevation > 0.05
		# Keep a dim "moonlight" at night instead of total darkness.
		if fltElevation < 0.0:
			nodSun.rotation.x += PI  # flip to light from above as the moon
			nodSun.light_energy = 0.15
	if nodWorldEnvironment and nodWorldEnvironment.environment.sky:
		var resSkyMat := nodWorldEnvironment.environment.sky.sky_material as ProceduralSkyMaterial
		if resSkyMat:
			resSkyMat.sky_top_color = resSkyTop.sample(fltDayFraction)
			resSkyMat.sky_horizon_color = resSkyHorizon.sample(fltDayFraction)
			resSkyMat.ground_horizon_color = resSkyHorizon.sample(fltDayFraction).darkened(0.3)
			resSkyMat.ground_bottom_color = Color(0.05, 0.05, 0.05)
		nodWorldEnvironment.environment.ambient_light_energy = lerpf(0.15, 1.0, clampf(fltElevation + 0.3, 0.0, 1.0))
	var intHour := int(fltTimeOfDay)
	if intHour != _intLastHour:
		_intLastHour = intHour
		hour_changed.emit(intHour)
	var bolDayNow := fltTimeOfDay >= 6.0 and fltTimeOfDay < 18.5
	if bolDayNow != bolIsDay:
		bolIsDay = bolDayNow
		if bolIsDay:
			day_started.emit()
		else:
			night_started.emit()


func get_clock_text() -> String:
	var intMinutes := int(fmod(fltTimeOfDay, 1.0) * 60.0)
	return "%02d:%02d" % [int(fltTimeOfDay), intMinutes]
