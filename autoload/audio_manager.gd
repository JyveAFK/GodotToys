extends Node
## Sound effects + music - autoloaded as `AudioManager`.
##
## Patterns shown:
##   * Creating audio buses in code (normally done in the Audio bottom panel,
##     saved to default_bus_layout.tres).
##   * A pool of AudioStreamPlayers so many SFX can overlap without creating
##     nodes every time.
##   * Positional 3D one-shots that free themselves.
##   * Music crossfade between two players with a Tween.
##   * Generating an AudioStreamWAV in code (no audio files needed).
##
##   AudioManager.play_sfx(AudioManager.beep(880.0, 0.08))
##   AudioManager.play_sfx_3d(resStream, global_position)
##   AudioManager.play_music(resStream, 1.5)

const SFX_POOL_SIZE := 12

var _nodSfxPoolArray: Array[AudioStreamPlayer] = []
var _intNextSfx := 0
var _nodMusicA := AudioStreamPlayer.new()
var _nodMusicB := AudioStreamPlayer.new()
var _nodMusicCurrent: AudioStreamPlayer
var _dicBeepCache := {}


func _ready() -> void:
	# Keep playing while the game is paused (menus still need clicks).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for intIndex in SFX_POOL_SIZE:
		var nodAudioStreamPlayer := AudioStreamPlayer.new()
		nodAudioStreamPlayer.bus = &"SFX"
		add_child(nodAudioStreamPlayer)
		_nodSfxPoolArray.append(nodAudioStreamPlayer)
	for nodAudioStreamPlayer: AudioStreamPlayer in [_nodMusicA, _nodMusicB]:
		nodAudioStreamPlayer.bus = &"Music"
		add_child(nodAudioStreamPlayer)
	_nodMusicCurrent = _nodMusicA


func _ensure_bus(strBusName: String) -> void:
	if AudioServer.get_bus_index(strBusName) != -1:
		return
	AudioServer.add_bus()
	var intIdx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(intIdx, strBusName)
	AudioServer.set_bus_send(intIdx, &"Master")


## Plays a non-positional sound. Round-robins through the pool.
func play_sfx(resStream: AudioStream, fltVolumeDb := 0.0, fltPitchVariation := 0.05) -> void:
	if resStream == null:
		return
	var nodAudioStreamPlayer := _nodSfxPoolArray[_intNextSfx]
	_intNextSfx = (_intNextSfx + 1) % SFX_POOL_SIZE
	nodAudioStreamPlayer.stream = resStream
	nodAudioStreamPlayer.volume_db = fltVolumeDb
	nodAudioStreamPlayer.pitch_scale = 1.0 + randf_range(-fltPitchVariation, fltPitchVariation)
	nodAudioStreamPlayer.play()


## Plays a sound at a 3D position. The player frees itself when done.
func play_sfx_3d(resStream: AudioStream, vc3Position: Vector3, fltVolumeDb := 0.0) -> void:
	if resStream == null:
		return
	var nodAudioStreamPlayer3D := AudioStreamPlayer3D.new()
	nodAudioStreamPlayer3D.stream = resStream
	nodAudioStreamPlayer3D.bus = &"SFX"
	nodAudioStreamPlayer3D.volume_db = fltVolumeDb
	get_tree().current_scene.add_child(nodAudioStreamPlayer3D)
	nodAudioStreamPlayer3D.global_position = vc3Position
	nodAudioStreamPlayer3D.finished.connect(nodAudioStreamPlayer3D.queue_free)
	nodAudioStreamPlayer3D.play()


## Crossfades to a new music track.
func play_music(resStream: AudioStream, fltFadeTime := 1.0) -> void:
	if _nodMusicCurrent.stream == resStream and _nodMusicCurrent.playing:
		return
	var nodOld := _nodMusicCurrent
	var nodNext := _nodMusicB if nodOld == _nodMusicA else _nodMusicA
	nodNext.stream = resStream
	nodNext.volume_db = -60.0
	nodNext.play()
	var objTween := create_tween().set_parallel()
	objTween.tween_property(nodNext, "volume_db", 0.0, fltFadeTime)
	objTween.tween_property(nodOld, "volume_db", -60.0, fltFadeTime)
	objTween.chain().tween_callback(nodOld.stop)
	_nodMusicCurrent = nodNext


func stop_music(fltFadeTime := 1.0) -> void:
	var nodAudioStreamPlayer := _nodMusicCurrent
	create_tween().tween_property(nodAudioStreamPlayer, "volume_db", -60.0, fltFadeTime).finished.connect(nodAudioStreamPlayer.stop)


## Generates (and caches) a short sine "beep" as 16-bit PCM.
func beep(fltFrequency := 440.0, fltDuration := 0.1, fltVolume := 0.4) -> AudioStreamWAV:
	var vc3CacheKey := Vector3(fltFrequency, fltDuration, fltVolume)
	if _dicBeepCache.has(vc3CacheKey):
		return _dicBeepCache[vc3CacheKey]
	var intMixRate := 22050
	var intFrames := int(intMixRate * fltDuration)
	var intDataArray := PackedByteArray()
	intDataArray.resize(intFrames * 2)
	for intIndex in intFrames:
		var fltTime := float(intIndex) / intMixRate
		var fltEnvelope := 1.0 - float(intIndex) / intFrames  # linear fade out, avoids clicks
		var fltSample := sin(TAU * fltFrequency * fltTime) * fltVolume * fltEnvelope
		intDataArray.encode_s16(intIndex * 2, int(clampf(fltSample, -1.0, 1.0) * 32767.0))
	var resWav := AudioStreamWAV.new()
	resWav.format = AudioStreamWAV.FORMAT_16_BITS
	resWav.mix_rate = intMixRate
	resWav.stereo = false
	resWav.data = intDataArray
	_dicBeepCache[vc3CacheKey] = resWav
	return resWav
