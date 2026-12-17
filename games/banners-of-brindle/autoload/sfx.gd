extends Node
## Lightweight procedural tabletop sound effects (dice clatter, march horn, capture chime, click).

var _players: Array[AudioStreamPlayer] = []
var _next_p: int = 0


func _ready() -> void:
	for _i in range(4):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play_ui(kind: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match kind:
		"click":
			_tone(520.0, 0.045, 0.15, 600.0)
		"muster":
			_tone(420.0, 0.06, 0.18, 520.0)
		"clash":
			_tone(290.0, 0.12, 0.22, 130.0)
		"capture":
			_tone(440.0, 0.16, 0.22, 680.0)
		"cancel":
			_tone(300.0, 0.07, 0.14, 210.0)
		"trophy":
			_tone(523.25, 0.20, 0.24, 784.0)


func _tone(freq_start: float, dur: float, amp: float, freq_end: float) -> void:
	if _players.is_empty():
		return
	var rate := 22050
	var count := maxi(1, int(float(rate) * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(rate)
		var env := (1.0 - t) * (1.0 - t)
		var s := sin(phase) * amp * env
		var val := clampi(int(s * 32767.0), -32767, 32767)
		pcm[i * 2] = val & 0xFF
		pcm[i * 2 + 1] = (val >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = pcm
	var p: AudioStreamPlayer = _players[_next_p]
	_next_p = (_next_p + 1) % _players.size()
	p.stream = stream
	p.play()
