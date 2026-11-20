extends Node
## Music and sound effects. Autoloaded as `Audio`.
##
##   Audio.music("depot")     crossfades; the same id again doesn't restart it
##   Audio.music("none")      fades the music out (so does "")
##   Audio.sfx("confirm")     from a small pool, so sounds can overlap
##
## Ids map to files in res://audio/manifest.json. Unknown ids are ignored, so
## anyone can call these before the sound exists. Volumes go through the
## Music and SFX buses (made here at startup) and come from Settings.

const MANIFEST := "res://audio/manifest.json"
const Settings := preload("res://scripts/ui/settings.gd")
const POOL_SIZE := 10
const SILENT_DB := -40.0

var _music_paths := {}
var _sfx_paths := {}
var _cache := {}
var _decks: Array = []      # two players for crossfades
var _active := 0
var _current := ""
var _pool: Array = []
var _next := 0
var _fades: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # music keeps playing under the pause menu
	_ensure_bus("Music")
	_ensure_bus("SFX")
	if FileAccess.file_exists(MANIFEST):
		var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if data is Dictionary:
			_music_paths = data.get("music", {})
			_sfx_paths = data.get("sfx", {})
	for i in 2:
		var deck := AudioStreamPlayer.new()
		deck.bus = "Music"
		deck.volume_db = SILENT_DB
		add_child(deck)
		_decks.append(deck)
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_pool.append(player)
	Settings.load_file()
	Settings.apply()


func music(id: String, fade := 1.2) -> void:
	if id == "none":
		id = ""
	if id == _current:
		return
	if id == "":
		stop_music(fade)
		return
	var stream := _stream(_music_paths.get(id, ""))
	if stream == null:
		return
	_loop(stream)
	for tween in _fades:
		tween.kill()
	_fades.clear()
	var old: AudioStreamPlayer = _decks[_active]
	_active = 1 - _active
	var deck: AudioStreamPlayer = _decks[_active]
	deck.stream = stream
	deck.volume_db = SILENT_DB if fade > 0.0 else 0.0
	deck.play()
	_current = id
	if fade > 0.0:
		_fade(deck, 0.0, fade, false)
		if old.playing:
			_fade(old, SILENT_DB, fade, true)
	else:
		old.stop()


func stop_music(fade := 1.0) -> void:
	_current = ""
	for deck in _decks:
		if deck.playing:
			if fade > 0.0:
				_fade(deck, SILENT_DB, fade, true)
			else:
				deck.stop()


func current_music() -> String:
	return _current


func has_sound(id: String) -> bool:
	return _sfx_paths.has(id) or _music_paths.has(id)


## pitch_jitter: random pitch spread (0.05 = ±5%) so repeated hits don't drone.
func sfx(id: String, pitch_jitter := 0.0, volume_db := 0.0) -> void:
	var stream := _stream(_sfx_paths.get(id, ""))
	if stream == null:
		return
	var player: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


func _fade(deck: AudioStreamPlayer, to_db: float, time: float, stop_after: bool) -> void:
	var tween := create_tween()
	tween.tween_property(deck, "volume_db", to_db, time).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tween.tween_callback(deck.stop)
	_fades.append(tween)


func _stream(path: String) -> AudioStream:
	if path == "":
		return null
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Music files are seamless loops by construction; switch looping on here so
## the import settings don't matter.
func _loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(round(stream.get_length() * stream.mix_rate))


func _ensure_bus(bus: String) -> void:
	if AudioServer.get_bus_index(bus) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, "Master")
