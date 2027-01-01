extends Node
## Plays the sounds of the game (autoload "Sfx"). The files were made with
## tools/make_sounds.py; a missing one is simply silent.

const PATH := "res://assets/sounds/%s.wav"
const VOICES := 14

var _flat: Array[AudioStreamPlayer] = []
var _near: Array[AudioStreamPlayer3D] = []
var _streams: Dictionary = {}
var _loops: Dictionary = {}
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Sounds", "Music"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in VOICES:
		var flat := AudioStreamPlayer.new()
		flat.bus = "Sounds"
		add_child(flat)
		_flat.append(flat)
		var near := AudioStreamPlayer3D.new()
		near.bus = "Sounds"
		near.unit_size = 6.0
		near.max_distance = 70.0
		add_child(near)
		_near.append(near)


func _stream(id: String) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = load(PATH % id) if ResourceLoader.exists(PATH % id) else null
	return _streams[id]


## A sound for the player himself, or at a place in the world.
func play(id: String, at := Vector3.INF, volume := 0.0, wobble := 0.08) -> void:
	var stream := _stream(id)
	if stream == null or DisplayServer.get_name() == "headless":
		return
	_next = (_next + 1) % VOICES
	var voice: Node = _near[_next] if at.is_finite() else _flat[_next]
	if at.is_finite():
		voice.global_position = at
	voice.stream = stream
	voice.volume_db = volume
	voice.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	voice.play()


## Background that fades in and out: wind, rain, crickets, music.
func loop(id: String, loud: float, bus := "Sounds") -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _loops.has(id):
		var stream := _stream(id)
		if stream == null:
			return
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		var voice := AudioStreamPlayer.new()
		voice.stream = stream
		voice.bus = bus
		voice.volume_db = -60.0
		add_child(voice)
		_loops[id] = [voice, 0.0]
	_loops[id][1] = loud


func stop_loops() -> void:
	for id in _loops:
		_loops[id][1] = 0.0


func _process(delta: float) -> void:
	for id in _loops:
		var voice: AudioStreamPlayer = _loops[id][0]
		var now := move_toward(db_to_linear(voice.volume_db), _loops[id][1], delta * 0.5)
		voice.volume_db = linear_to_db(maxf(now, 0.0005))
		if now > 0.001 and not voice.playing:
			voice.play()
		elif now <= 0.001 and voice.playing:
			voice.stop()


func set_volume(bus: String, part: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(part, 0.0001)))
