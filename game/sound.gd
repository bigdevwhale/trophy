extends Node
## Autoload "Snd": the few close sounds and the low ambience. No music in a fight – silence is the device.
## Two buses with their own volume: Sfx (paper, blade, wax) and Ambience (wind, the beast breathing, a far bell).

const M = preload("res://game/meta.gd")

var _cache := {}
var _pool: Array = []
var _amb: AudioStreamPlayer
var _amb_name := ""
var _idle := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Sfx", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for k in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_pool.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "Ambience"
	add_child(_amb)
	apply_volumes()

func apply_volumes() -> void:
	M.load_meta()
	for bus in ["Sfx", "Ambience"]:
		var v: float = float(M.d.get("vol_sfx" if bus == "Sfx" else "vol_amb", 0.8))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), v <= 0.001)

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

## A looping bed (wind) or nothing. In a fight there is no bed: only the beast breathing now and then.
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
	_amb.volume_db = -8
	_amb.play()

func _process(delta: float) -> void:
	# the silence of a fight is broken only by near, rare sounds
	if _amb_name != "fight":
		return
	_idle += delta
	if _idle > randf_range(9.0, 16.0):
		_idle = 0.0
		play(["breath", "drip", "creak", "drip"][randi() % 4], -10.0, 0.15)
