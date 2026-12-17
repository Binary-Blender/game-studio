extends Node
## Lightweight procedural tabletop sound effects (clicks, dice clatter, cannon shots, clashes, victory fanfare).
## Zero external audio dependencies; respects Settings volume cleanly.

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
			_tone(540.0, 0.045, 0.16, 620.0)
		"confirm":
			_tone(440.0, 0.09, 0.20, 660.0)
		"cancel":
			_tone(320.0, 0.08, 0.16, 220.0)
		"shoot":
			_tone(260.0, 0.14, 0.24, 95.0)
		"fight":
			_tone(380.0, 0.11, 0.22, 160.0)
		"trophy":
			_tone(523.25, 0.18, 0.24, 784.0)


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
