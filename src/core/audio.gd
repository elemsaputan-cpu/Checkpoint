extends Node
## Music, ambience and effects on separate buses with volume and mute settings.

var _music: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var current_music := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_music = _player("Music")
	_amb = _player("SFX")
	for i in 8:
		_pool.append(_player("SFX"))
	apply()

func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func apply() -> void:
	var s: Dictionary = Save.data.settings
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(s.master, 0.0001)))
	AudioServer.set_bus_mute(0, s.mute)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(s.music, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(s.sfx, 0.0001)))

func _stream(n: String, loop: bool) -> AudioStream:
	var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
	s.loop = loop
	return s

func music(n: String) -> void:
	if n == current_music and _music.playing:
		return
	current_music = n
	_music.stream = _stream(n, true)
	_music.play()

func ambience(n: String) -> void:
	if n == "":
		_amb.stop()
		return
	_amb.stream = _stream(n, true)
	_amb.play()

func play(n: String, pitch := 1.0) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _stream(n, false)
	p.pitch_scale = pitch
	p.play()
