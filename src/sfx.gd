extends Node
## Tiny synthesized sounds, so the prototype ships without audio files.

const RATE := 22050

var enabled := true
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	_streams = {
		"chime": _make([[523.25, 523.25, 0.24], [783.99, 783.99, 0.65]], 9000.0),
		"click": _make([[900.0, 500.0, 0.04]]),
		"drop": _make([[220.0, 140.0, 0.07]]),
		"pop": _make([[350.0, 900.0, 0.09]]),
		"new": _make([[660.0, 660.0, 0.08], [880.0, 880.0, 0.12]]),
		"rare": _make([[660.0, 660.0, 0.08], [830.0, 830.0, 0.08], [990.0, 990.0, 0.08], [1320.0, 1320.0, 0.22]]),
		"buy": _make([[500.0, 750.0, 0.1]]),
	}
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = linear_to_db(0.3)
		add_child(p)
		_players.append(p)


func play(id: String) -> void:
	if not enabled or not _streams.has(id):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[id]
	p.play()


## notes: [start_hz, end_hz, seconds]
func _make(notes: Array, amplitude := 16000.0) -> AudioStreamWAV:
	var data := PackedByteArray()
	for note in notes:
		var count := int(RATE * float(note[2]))
		var offset := data.size()
		data.resize(offset + count * 2)
		var phase := 0.0
		for i in count:
			var k := float(i) / count
			phase += TAU * lerpf(note[0], note[1], k) / RATE
			var env := minf(1.0, i / 60.0) * pow(1.0 - k, 1.6)
			data.encode_s16(offset + i * 2, int(sin(phase) * env * amplitude))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
