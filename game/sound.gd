extends Node
## Autoload "Snd". Great beasts have their own music. An ordinary fight keeps the local theme, quieter.
## Independent buses for close sounds, ambience and music.

const M = preload("res://game/meta.gd")
const FIGHT_LEVEL := 0.7  # the local theme steps back so blows and breath stay in front
const WIND_DB := -17.0  # barely there: felt under the music, not heard as hiss
const VOLUMES := {"Sfx": "vol_sfx", "Ambience": "vol_amb", "Music": "vol_music"}

var _cache := {}
var _pool: Array = []
var _amb: AudioStreamPlayer
var _amb_name := ""
var _idle := 0.0
var _music: Array[AudioStreamPlayer] = []
var _music_name := ""
var _music_level := 1.0
var _fade: Tween
var _suspended := false
var _before_buyer: AudioStream
var _return_position := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in VOLUMES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for k in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_pool.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "Ambience"
	add_child(_amb)
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		add_child(player)
		_music.append(player)
	# Load the short sounds up front: the first press must not wait for the disk.
	for file in ResourceLoader.list_directory("res://audio"):
		if file.ends_with(".wav"):
			_stream(file.get_basename())
	if M.d.is_empty():
		M.load_meta()
	apply_volumes()

func apply_volumes() -> void:
	var defaults := M.defaults()
	for bus in VOLUMES:
		var key: String = VOLUMES[bus]
		var v := float(M.d.get(key, defaults[key]))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), v <= 0.001)

func _start_music(track: AudioStreamOggVorbis) -> AudioStreamPlayer:
	# Reverse an unfinished transition in place, e.g. a quick visit to the Buyer.
	for player in _music:
		if player.playing and player.stream == track:
			return player
	# On a third request during a crossfade, keep the louder player audible.
	var next := _music[0]
	if next.playing and (not _music[1].playing or _music[1].volume_db < next.volume_db):
		next = _music[1]
	next.stream = track
	next.volume_linear = 0.0
	next.play(_return_position if track == _before_buyer else 0.0)
	next.stream_paused = _suspended
	return next

func _stop_music(player: AudioStreamPlayer) -> void:
	# Save the position at the end of the fade for longer visits.
	if _music_name == "buyer" and player.playing:
		_before_buyer = player.stream
		_return_position = player.get_playback_position()
	player.stop()

## Keep the requested name even after the one-shot ending finishes.
func music(name: String, fade := 2.0, level := 1.0) -> void:
	if name == _music_name and is_equal_approx(level, _music_level):
		return
	# a finished ending must not start again only because the level changed
	if name == _music_name and not _music.any(func(p): return p.playing):
		_music_level = level
		return
	_music_name = name
	_music_level = level
	if _fade and _fade.is_valid():
		_fade.kill()
	var path := "res://audio/music/%s.ogg" % name
	var incoming: AudioStreamPlayer
	if name != "" and ResourceLoader.exists(path):
		var track := load(path) as AudioStreamOggVorbis
		if track:
			track.loop = name != "ending"
			incoming = _start_music(track)
	if name != "buyer":
		_before_buyer = null
	# The themes differ in key and tempo, so they take turns: the old one leaves, then the new one enters.
	var leave := 0.0
	for player in _music:
		if player != incoming and player.playing and player.volume_linear > 0.01:
			leave = fade * (0.4 if incoming else 1.0)
	_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for player in _music:
		if player == incoming:
			_fade.tween_property(player, "volume_linear", level, fade - leave).set_ease(Tween.EASE_OUT).set_delay(leave)
		else:
			_fade.tween_property(player, "volume_linear", 0.0, leave).set_ease(Tween.EASE_IN)
			_fade.tween_callback(_stop_music.bind(player)).set_delay(leave)
	if _suspended:
		_fade.pause()

## A great beast brings its own theme; any other fight keeps what was playing, a step quieter.
func fight_music(great_beast: bool) -> void:
	if great_beast:
		music("boss", 1.5)
	else:
		music(_music_name, 1.5, FIGHT_LEVEL)

func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_PAUSED and what != NOTIFICATION_APPLICATION_RESUMED:
		return
	_suspended = what == NOTIFICATION_APPLICATION_PAUSED
	for player in _music:
		player.stream_paused = _suspended
	if _fade and _fade.is_valid():
		if _suspended:
			_fade.pause()
		else:
			_fade.play()

func _stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var path := "res://audio/%s.wav" % name
		_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[name]

## One short sound; pitch varies a little so repeats do not sound mechanical.
func play(name: String, vol_db := 0.0, pitch_spread := 0.08) -> void:
	var s := _stream(name)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = vol_db
			p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
			p.play()
			return

## A looping bed (wind) or nothing. In a fight there is no wind: only the beast breathing now and then.
func ambience(name: String) -> void:
	if name == _amb_name:
		return
	_amb_name = name
	if name == "" or name == "fight":
		_amb.stop()
		return
	var s := _stream(name)
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
	_amb.stream = s
	_amb.volume_db = WIND_DB
	_amb.play()

func _process(delta: float) -> void:
	# near, rare sounds over the quieter theme of an ordinary fight
	if _amb_name != "fight" or _music_name == "boss":
		return
	_idle += delta
	if _idle > randf_range(9.0, 16.0):
		_idle = 0.0
		play(["breath", "drip", "creak", "drip"][randi() % 4], -10.0, 0.15)
