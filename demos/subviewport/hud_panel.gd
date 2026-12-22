extends Control
## An ordinary 2D UI scene (Control). The demo renders it inside a SubViewport
## and puts the result on a 3D mesh - a "diegetic" HUD like a cockpit screen.
## Because the demo forwards mouse events into the SubViewport, the buttons
## and slider below work when clicked in 3D. Nothing here knows about that.

var ammo := 12
var _time := 0.0

@onready var _health: ProgressBar = %Health
@onready var _ammo_label: Label = %Ammo
@onready var _clock: Label = %Clock
@onready var _power: HSlider = %Power
@onready var _power_label: Label = %PowerLabel
@onready var _log: Label = %Log


func _ready() -> void:
	%Fire.pressed.connect(_fire)
	%Reload.pressed.connect(func() -> void:
		ammo = 12
		_log.text = "Reloaded"
		_update())
	_power.value_changed.connect(func(v: float) -> void: _power_label.text = "Shield power %d%%" % v)
	_update()


func _process(delta: float) -> void:
	_time += delta
	_health.value = 60.0 + sin(_time * 0.8) * 30.0  # something animated, to prove it's live
	_clock.text = "T+%05.1f" % _time


func _fire() -> void:
	if ammo <= 0:
		_log.text = "Click! Empty - reload"
		return
	ammo -= 1
	_log.text = "Bang! (fired from a 3D screen)"
	AudioManager.play_sfx(AudioManager.beep(300.0, 0.06))
	_update()


func _update() -> void:
	_ammo_label.text = "AMMO %02d / 12" % ammo
