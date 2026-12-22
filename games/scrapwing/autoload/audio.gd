extends Node
## Plays Scrapwing's sounds by id (audio/manifest.json), on the Effects bus, from a small
## pool of players so overlapping sounds don't cut each other off. A sound played again
## within its min_gap_ms is skipped, so a busy screen (shots, hits and explosions every
## frame) doesn't become a wall of noise. An unknown id is skipped with a warning
## (stack/04-art-and-audio.md). Made from Rustline's.
## Music (the owner's Suno tracks, "music" in the manifest: the title, the stages, the boss, the ending) plays on the Music
## bus and carries on across screens; each track's looping is set in its .import file.

const MANIFEST := "res://audio/manifest.json"
const VOICES := 16

## The last sound actually played, for tests.
var last_played := ""
var music: AudioStreamPlayer

var _sounds := {}   # id -> {"stream", "volume_db", "min_gap_ms"}
var _tracks := {}   # id -> {"stream", "volume_db"}
## The track playing (or last asked for), for tests.
var current_track := ""
var _last_at := {}  # id -> Time.get_ticks_msec() when last played
var _players: Array = []
var _next := 0
var _warned := {}
var _quitting := false


func _ready() -> void:
	var json := JSON.new()
	var manifest = json.data if json.parse(FileAccess.get_file_as_string(MANIFEST)) == OK else {}
	var sounds = manifest.get("sounds", {}) if manifest is Dictionary else {}
	for id: String in sounds:
		var entry: Dictionary = sounds[id]
		var stream: AudioStream = load("res://audio/" + str(entry.file))
		if stream == null:
			push_warning("Sound %s: can't load audio/%s" % [id, entry.file])
			continue
		_sounds[id] = {"stream": stream, "volume_db": float(entry.get("volume_db", 0)), "min_gap_ms": int(entry.get("min_gap_ms", 0))}
	var tracks = manifest.get("music", {}) if manifest is Dictionary else {}
	for id: String in tracks:
		var stream: AudioStream = load("res://audio/" + str(tracks[id].file))
		if stream != null:
			_tracks[id] = {"stream": stream, "volume_db": float(tracks[id].get("volume_db", 0))}
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = "Effects"
		add_child(player)
		_players.append(player)
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	add_child(music)
	# Closing the window comes here too (_notification), so it quits the same careful way.
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Every way out of the game comes here. Quitting mid-song can leave the music's
## playback alive in the audio thread (an error in the log at exit), so stop all sound,
## give the audio thread a moment to let go, then quit.
func quit_game() -> void:
	# No new sounds while closing: one started in the last 0.1 s (a hit's clang)
	# outlived the quit and was reported as a leaked resource.
	_quitting = true
	music.stop()
	music.stream = null
	for player: AudioStreamPlayer in _players:
		player.stop()
		player.stream = null
	await get_tree().create_timer(0.1).timeout
	get_tree().quit()


## However the game ends (quit_game, or --quit-after in tests and recordings), let go of
## every sound so none is still playing, and reported as leaked, at exit.
func _exit_tree() -> void:
	_quitting = true
	music.stop()
	music.stream = null
	for player: AudioStreamPlayer in _players:
		player.stop()
		player.stream = null


func has_sound(id: String) -> bool:
	return _sounds.has(id)


## Plays a sound, optionally pitched (1.0 = as made). False if it's unknown or too soon.
func play(id: String, pitch := 1.0) -> bool:
	if _quitting:
		return false
	if not _sounds.has(id):
		if not _warned.has(id):
			_warned[id] = true
			push_warning("No sound called %s in audio/manifest.json" % id)
		return false
	var sound: Dictionary = _sounds[id]
	var now := Time.get_ticks_msec()
	if _last_at.has(id) and now - int(_last_at[id]) < int(sound.min_gap_ms):
		return false
	_last_at[id] = now
	var player := _free_player()
	player.stream = sound.stream
	player.volume_db = sound.volume_db
	player.pitch_scale = pitch
	player.play()
	last_played = id
	return true


## Starts a music track, unless it's already the one playing (so moving between the
## title and a level doesn't restart the song). False if there's no such track.
func play_music(id: String) -> bool:
	if not _tracks.has(id):
		# Until the owner's theme arrives every call lands here, so say it once.
		if not _warned.has("music:" + id):
			_warned["music:" + id] = true
			push_warning("No music called %s in audio/manifest.json" % id)
		return false
	if current_track == id and (music.playing or DisplayServer.get_name() == "headless"):
		return true
	current_track = id
	music.stream = _tracks[id].stream
	music.volume_db = _tracks[id].volume_db
	# Headless runs (tests, CI, the release smoke test) can't be heard, and their dummy
	# audio driver stops mixing before exit, so a playing MP3 is reported as leaked.
	if DisplayServer.get_name() != "headless":
		music.play()
	return true


func has_track(id: String) -> bool:
	return _tracks.has(id)


## An idle player, or (all busy) the one started longest ago.
func _free_player() -> AudioStreamPlayer:
	for i in VOICES:
		var player: AudioStreamPlayer = _players[(_next + i) % VOICES]
		if not player.playing:
			_next = (_next + i + 1) % VOICES
			return player
	var oldest: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % VOICES
	return oldest
