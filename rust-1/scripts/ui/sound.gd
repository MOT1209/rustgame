extends Node
## Plays every sound and the music. All files come from tools/make_sounds.py.

const FOLDER := "res://assets/sounds/%s.ogg"
const VOICES := 10  # of each kind; the oldest one is taken when all are busy
const HEARD_AT := 45.0
const FADE := 0.35  # of the music, per second
## Repeated again and again, they should not sound like a machine.
const WOBBLE := 0.08

var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _next_flat := 0
var _next_placed := 0
var _loops: Dictionary = {}  # id -> AudioStreamPlayer
var _wanted: Dictionary = {}  # id -> volume 0..1
var _streams: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "Effects"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = "Effects"
		add_child(voice)
		_flat.append(voice)
		var placed := AudioStreamPlayer3D.new()
		placed.bus = "Effects"
		placed.max_distance = HEARD_AT
		placed.unit_size = 7.0
		add_child(placed)
		_placed.append(placed)


func _stream(id: String) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = load(FOLDER % id)
	return _streams[id]


## Something the player does himself.
func play(id: String) -> void:
	var voice := _flat[_next_flat]
	_next_flat = (_next_flat + 1) % VOICES
	voice.stream = _stream(id)
	voice.pitch_scale = randf_range(1.0 - WOBBLE, 1.0 + WOBBLE)
	voice.play()


## Something that happens at a place in the world.
func play_at(id: String, at: Vector3) -> void:
	var voice := _placed[_next_placed]
	_next_placed = (_next_placed + 1) % VOICES
	voice.stream = _stream(id)
	voice.pitch_scale = randf_range(1.0 - WOBBLE, 1.0 + WOBBLE)
	voice.global_position = at
	voice.play()


## Music, rain, wind: fades to this volume and repeats until it is 0.
func background(id: String, volume: float) -> void:
	_wanted[id] = volume
	if volume > 0.0 and not _loops.has(id):
		var player := AudioStreamPlayer.new()
		player.stream = _stream(id)
		player.stream.loop = true
		player.bus = "Music" if id.begins_with("music") else "Effects"
		player.volume_linear = 0.0
		add_child(player)
		player.play()
		_loops[id] = player


func silence() -> void:
	for id in _wanted:
		_wanted[id] = 0.0


func _process(delta: float) -> void:
	for id in _loops.keys():
		var player: AudioStreamPlayer = _loops[id]
		player.volume_linear = move_toward(player.volume_linear, _wanted[id], delta * FADE)
		if player.volume_linear <= 0.0 and _wanted[id] <= 0.0:
			player.queue_free()
			_loops.erase(id)
