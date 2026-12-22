class_name DayNightCycle
extends Node
## Reusable day/night controller. Point it at a DirectionalLight3D and a
## WorldEnvironment that uses a ProceduralSkyMaterial.
##
##   time_of_day: 0..24 hours. 6 = sunrise, 12 = noon, 18 = sunset.
##   Sun pitch follows the time; colours/energy are sampled from Gradients /
##   Curves, which you could also author in the Inspector (@export them).
##   Emits signals other systems hook into (lamps, NPC schedules, shops).

signal hour_changed(hour: int)
signal day_started
signal night_started

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
@export_range(0.0, 24.0) var time_of_day := 8.0
@export var day_length_seconds := 120.0  ## real seconds per in-game day
@export var time_scale := 1.0
@export var paused := false

var is_day := true
var _last_hour := -1

# Colours across the day, keyed by time/24.
var sky_top := _gradient([0.0, 0.22, 0.3, 0.5, 0.72, 0.8, 1.0], [
	Color(0.02, 0.02, 0.06), Color(0.1, 0.12, 0.3), Color(0.3, 0.5, 0.85), Color(0.25, 0.5, 0.9),
	Color(0.3, 0.4, 0.75), Color(0.08, 0.06, 0.2), Color(0.02, 0.02, 0.06)])
var sky_horizon := _gradient([0.0, 0.22, 0.27, 0.5, 0.73, 0.78, 1.0], [
	Color(0.03, 0.03, 0.08), Color(0.9, 0.45, 0.25), Color(0.75, 0.8, 0.9), Color(0.7, 0.8, 0.9),
	Color(0.95, 0.5, 0.25), Color(0.1, 0.06, 0.15), Color(0.03, 0.03, 0.08)])
var sun_color := _gradient([0.0, 0.25, 0.35, 0.5, 0.65, 0.75, 1.0], [
	Color(0.3, 0.35, 0.6), Color(1.0, 0.5, 0.3), Color(1, 0.9, 0.75), Color(1, 0.98, 0.92),
	Color(1, 0.85, 0.7), Color(1.0, 0.45, 0.25), Color(0.3, 0.35, 0.6)])


static func _gradient(offsets: Array, colors: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	return g


func _process(delta: float) -> void:
	if not paused:
		time_of_day = fmod(time_of_day + delta * time_scale * 24.0 / day_length_seconds, 24.0)
	apply()


func apply() -> void:
	var t := time_of_day / 24.0
	# angle: 0 at noon, -PI/2 at sunrise (6h), +PI/2 at sunset (18h), PI at midnight.
	# A DirectionalLight3D shines along its -Z, so rotation.x = -90° is straight
	# down (noon) and 0/-180° are the two horizons.
	var angle := (t - 0.5) * TAU
	var elevation := cos(angle)  # 1 at noon, 0 at the horizon, -1 at midnight
	if sun:
		sun.rotation = Vector3(angle - PI / 2.0, deg_to_rad(-35.0), 0.0)
		sun.light_color = sun_color.sample(t)
		sun.light_energy = clampf(elevation * 1.6 + 0.1, 0.0, 1.4)
		sun.shadow_enabled = elevation > 0.05
		# Keep a dim "moonlight" at night instead of total darkness.
		if elevation < 0.0:
			sun.rotation.x += PI  # flip to light from above as the moon
			sun.light_energy = 0.15
	if world_environment and world_environment.environment.sky:
		var sky_mat := world_environment.environment.sky.sky_material as ProceduralSkyMaterial
		if sky_mat:
			sky_mat.sky_top_color = sky_top.sample(t)
			sky_mat.sky_horizon_color = sky_horizon.sample(t)
			sky_mat.ground_horizon_color = sky_horizon.sample(t).darkened(0.3)
			sky_mat.ground_bottom_color = Color(0.05, 0.05, 0.05)
		world_environment.environment.ambient_light_energy = lerpf(0.15, 1.0, clampf(elevation + 0.3, 0.0, 1.0))
	var hour := int(time_of_day)
	if hour != _last_hour:
		_last_hour = hour
		hour_changed.emit(hour)
	var day_now := time_of_day >= 6.0 and time_of_day < 18.5
	if day_now != is_day:
		is_day = day_now
		if is_day:
			day_started.emit()
		else:
			night_started.emit()


func get_clock_text() -> String:
	var minutes := int(fmod(time_of_day, 1.0) * 60.0)
	return "%02d:%02d" % [int(time_of_day), minutes]
