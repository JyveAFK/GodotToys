extends Control
## An ordinary 2D UI scene (Control). The demo renders it inside a SubViewport
## and puts the result on a 3D mesh - a "diegetic" HUD like a cockpit screen.
## Because the demo forwards mouse events into the SubViewport, the buttons
## and slider below work when clicked in 3D. Nothing here knows about that.

var intAmmo := 12
var _fltTime := 0.0

@onready var _nodHealth: ProgressBar = %Health
@onready var _nodAmmoLabel: Label = %Ammo
@onready var _nodClock: Label = %Clock
@onready var _nodPower: HSlider = %Power
@onready var _nodPowerLabel: Label = %PowerLabel
@onready var _nodLog: Label = %Log


func _ready() -> void:
	%Fire.pressed.connect(_fire)
	%Reload.pressed.connect(func() -> void:
		intAmmo = 12
		_nodLog.text = "Reloaded"
		_update())
	_nodPower.value_changed.connect(func(fltValue: float) -> void: _nodPowerLabel.text = "Shield power %d%%" % fltValue)
	_update()


func _process(fltDelta: float) -> void:
	_fltTime += fltDelta
	_nodHealth.value = 60.0 + sin(_fltTime * 0.8) * 30.0  # something animated, to prove it's live
	_nodClock.text = "T+%05.1f" % _fltTime


func _fire() -> void:
	if intAmmo <= 0:
		_nodLog.text = "Click! Empty - reload"
		return
	intAmmo -= 1
	_nodLog.text = "Bang! (fired from a 3D screen)"
	AudioManager.play_sfx(AudioManager.beep(300.0, 0.06))
	_update()


func _update() -> void:
	_nodAmmoLabel.text = "AMMO %02d / 12" % intAmmo
