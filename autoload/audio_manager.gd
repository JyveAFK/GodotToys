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
##   AudioManager.play_sfx_3d(stream, global_position)
##   AudioManager.play_music(stream, 1.5)

const SFX_POOL_SIZE := 12

var _sfx_pool: Array[AudioStreamPlayer] = []
var _next_sfx := 0
var _music_a := AudioStreamPlayer.new()
var _music_b := AudioStreamPlayer.new()
var _music_current: AudioStreamPlayer
var _beep_cache := {}


func _ready() -> void:
	# Keep playing while the game is paused (menus still need clicks).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)
	for p in [_music_a, _music_b]:
		p.bus = &"Music"
		add_child(p)
	_music_current = _music_a


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")


## Plays a non-positional sound. Round-robins through the pool.
func play_sfx(stream: AudioStream, volume_db := 0.0, pitch_variation := 0.05) -> void:
	if stream == null:
		return
	var p := _sfx_pool[_next_sfx]
	_next_sfx = (_next_sfx + 1) % SFX_POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


## Plays a sound at a 3D position. The player frees itself when done.
func play_sfx_3d(stream: AudioStream, position: Vector3, volume_db := 0.0) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	get_tree().current_scene.add_child(p)
	p.global_position = position
	p.finished.connect(p.queue_free)
	p.play()


## Crossfades to a new music track.
func play_music(stream: AudioStream, fade_time := 1.0) -> void:
	if _music_current.stream == stream and _music_current.playing:
		return
	var old := _music_current
	var next := _music_b if old == _music_a else _music_a
	next.stream = stream
	next.volume_db = -60.0
	next.play()
	var t := create_tween().set_parallel()
	t.tween_property(next, "volume_db", 0.0, fade_time)
	t.tween_property(old, "volume_db", -60.0, fade_time)
	t.chain().tween_callback(old.stop)
	_music_current = next


func stop_music(fade_time := 1.0) -> void:
	var p := _music_current
	create_tween().tween_property(p, "volume_db", -60.0, fade_time).finished.connect(p.stop)


## Generates (and caches) a short sine "beep" as 16-bit PCM.
func beep(frequency := 440.0, duration := 0.1, volume := 0.4) -> AudioStreamWAV:
	var key := Vector3(frequency, duration, volume)
	if _beep_cache.has(key):
		return _beep_cache[key]
	var mix_rate := 22050
	var frames := int(mix_rate * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / mix_rate
		var envelope := 1.0 - float(i) / frames  # linear fade out, avoids clicks
		var sample := sin(TAU * frequency * t) * volume * envelope
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	_beep_cache[key] = wav
	return wav
