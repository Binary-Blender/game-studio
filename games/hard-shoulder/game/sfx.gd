extends Node
## Every sound is synthesised at start-up into a short sample. No audio files.

const RATE := 22050
const VOICES := 20

var _bank := {}
var _voices: Array[AudioStreamPlayer] = []
var _vi := 0
var _engine: AudioStreamPlayer
var _budget := {}      # sound -> plays left this frame window
var muted := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_bank["mg"] = _make(0.07, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * exp(-t * 60.0) * 0.6 + sin(t * 900.0) * exp(-t * 80.0) * 0.4)
	_bank["cannon"] = _make(0.35, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.5 + sin(TAU * 70.0 * t * (1.0 - t)) * exp(-t * 9.0) * 0.8)
	_bank["rocket"] = _make(0.55, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * (1.0 - exp(-t * 30.0)) * exp(-t * 5.0) * 0.55)
	_bank["flame"] = _make(0.12, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * sin(PI * t / 0.12) * 0.25)
	_bank["boom"] = _make(1.4, func(t: float, r: RandomNumberGenerator) -> float:
		var n := (r.randf() * 2.0 - 1.0)
		return n * exp(-t * 4.0) * 0.7 + sin(TAU * 45.0 * t) * exp(-t * 3.0) * 0.6)
	_bank["ping"] = _make(0.22, func(t: float, _r: RandomNumberGenerator) -> float:
		return (sin(TAU * 1450.0 * t) * 0.5 + sin(TAU * 2930.0 * t) * 0.3) * exp(-t * 22.0))
	_bank["crunch"] = _make(0.2, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * exp(-t * 20.0) * 0.6 * (0.6 + 0.4 * sin(TAU * 180.0 * t)))
	_bank["clang"] = _make(0.6, func(t: float, _r: RandomNumberGenerator) -> float:
		return (sin(TAU * 520.0 * t) * 0.4 + sin(TAU * 1240.0 * t) * 0.3 + sin(TAU * 2210.0 * t) * 0.2) * exp(-t * 6.0))
	_bank["thud"] = _make(0.3, func(t: float, r: RandomNumberGenerator) -> float:
		return sin(TAU * 60.0 * t) * exp(-t * 14.0) * 0.9 + (r.randf() * 2.0 - 1.0) * exp(-t * 30.0) * 0.4)
	_bank["clunk"] = _make(0.15, func(t: float, _r: RandomNumberGenerator) -> float:
		return sin(TAU * 140.0 * t) * exp(-t * 30.0) * 0.7)
	_bank["coin"] = _make(0.35, func(t: float, _r: RandomNumberGenerator) -> float:
		var f := 1320.0 if t < 0.07 else 1760.0
		return sin(TAU * f * t) * exp(-t * 9.0) * 0.35)
	_bank["horn"] = _make(1.0, func(t: float, _r: RandomNumberGenerator) -> float:
		var f := 330.0 if fmod(t, 0.5) < 0.25 else 262.0
		var s := signf(sin(TAU * f * t)) * 0.25 + sin(TAU * f * 2.0 * t) * 0.1
		return s * minf(1.0, t * 30.0) * minf(1.0, (1.0 - t) * 8.0))
	_bank["click"] = _make(0.05, func(t: float, _r: RandomNumberGenerator) -> float:
		return sin(TAU * 1800.0 * t) * exp(-t * 90.0) * 0.4)
	_bank["buy"] = _make(0.3, func(t: float, _r: RandomNumberGenerator) -> float:
		return (sin(TAU * 880.0 * t) + sin(TAU * 1320.0 * t) * 0.6) * exp(-t * 10.0) * 0.25)
	_bank["warn"] = _make(0.4, func(t: float, _r: RandomNumberGenerator) -> float:
		return signf(sin(TAU * 740.0 * t)) * 0.15 * (1.0 if fmod(t, 0.2) < 0.1 else 0.0))
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_engine = AudioStreamPlayer.new()
	_engine.stream = _make_engine()
	_engine.volume_db = -14.0
	add_child(_engine)


func _make(dur: float, f: Callable) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in n:
		var t := float(i) / RATE
		var s := clampf(float(f.call(t, r)), -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _make_engine() -> AudioStreamWAV:
	var w := _make(1.0, func(t: float, r: RandomNumberGenerator) -> float:
		var f := 55.0
		var s := 0.0
		for k in range(1, 6):
			s += sin(TAU * f * k * t + k) / float(k)
		return s * 0.3 + (r.randf() * 2.0 - 1.0) * 0.05)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = RATE
	return w


func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if muted or not _bank.has(name):
		return
	var left: int = _budget.get(name, 3)
	if left <= 0:
		return
	_budget[name] = left - 1
	var p := _voices[_vi]
	_vi = (_vi + 1) % VOICES
	p.stream = _bank[name]
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()


func engine(on: bool, speed: float) -> void:
	if _engine == null:
		return
	if on and not muted:
		if not _engine.playing:
			_engine.play()
		_engine.pitch_scale = 0.7 + clampf(absf(speed) / 30.0, 0.0, 1.0) * 1.1
	elif _engine.playing:
		_engine.stop()


func _process(_dt: float) -> void:
	_budget.clear()
