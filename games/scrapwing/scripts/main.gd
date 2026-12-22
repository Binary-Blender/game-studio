extends Node
## Scrapwing's screens: the title (scripts/ui/title.gd) and a stage (scripts/game.gd), and
## the keyboard shortcuts (Esc: pause, resume, close a card, or quit from the title; F11:
## fullscreen). Each shortcut has an on-screen button.
##
## Demo arguments put the game in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line. Demo runs save to
## their own folder, never the player's.
##   --demo-play=SECONDS      start Stage 1; the bot flies that long first, at once
##                            (unhittable), then the screen shows
##   --demo-screen=game|pause|over|results|live|scores|settings|cover
##                            game: the stage, frozen where the bot left it; live: the bot
##                            keeps flying; over / results: those cards; scores and
##                            settings: over the title; cover: the logo over the stage for
##                            the Arcade cover (record it in a 600 x 900 window)
##   --demo-weapon=scatter|lance|arc  --demo-level=1..8  --demo-sub=darts|busters
##   --demo-difficulty=easy|normal|hard
##   --demo-text=large        large text for this run (not saved)
##   --demo-bench=SECONDS     measure frame times for that long, print them, quit

const Title := preload("res://scripts/ui/title.gd")
const Game := preload("res://scripts/game.gd")
const Art := preload("res://scripts/art.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")

var screen: Control
var _bench_left := 0.0
var _bench_warmup := 1.0
var _frames: Array = []
var _last_usec := 0
var _startup_ms := -1
var _demo := {}


func _ready() -> void:
	get_window().min_size = Vector2i(1024, 576)
	Art.warm()
	_demo = parse_args(OS.get_cmdline_user_args())
	if _demo.get("text", "") == "large":
		get_tree().root.get_node("Settings").text_scale = 1.25
	if not _demo.is_empty():
		var records: Node = get_tree().root.get_node("Records")
		records.path = "user://demo_saves/records.json"
		records.load_records()
		if _demo.has("play") or _demo.get("screen", "") == "scores":
			records.reset()
			for i in 6:
				records.record(480000 - i * 61000, ["normal", "easy", "hard"][i % 3], 1, i % 2 == 0)
	if _demo.has("play"):
		start_game(str(_demo.get("difficulty", "normal")))
		_apply_demo(screen)
	else:
		show_title()
		match str(_demo.get("screen", "")):
			"scores":
				screen.show_scores()
			"settings":
				screen.add_child(SettingsPanel.new())
			"cover":
				screen.cover_mode()
	_bench_left = float(_demo.get("bench", "0"))


func _apply_demo(game: Game) -> void:
	var w = game.world
	if _demo.has("weapon"):
		w.weapon = str(_demo.weapon)
	if _demo.has("level"):
		w.level = clampi(int(float(_demo.level)), 1, 8)
	if _demo.has("sub"):
		w.sub = str(_demo.sub)
		w.sub_level = 3
	game.fast_forward(float(_demo.play))
	match str(_demo.get("screen", "game")):
		"live":
			game.bot = preload("res://scripts/sim/bot.gd").new(w)
			w.invincible = true
		"pause":
			game.set_paused(true)
		"over":
			w.lives = 1
			w.invincible = false
			w.safe = 0.0
			w._hit_player()
			game._take_events(true)
		"results":
			game.fast_forward(600.0)
			if w.state != "done":
				w.state = "done"
				game._show_results()
		_:
			game.paused = true


func show_title() -> void:
	_swap(Title.new())
	screen.fly.connect(start_game)
	screen.quit_pressed.connect(_quit)
	var audio := get_tree().root.get_node_or_null("Audio")
	if audio != null:
		audio.play_music("title")


func start_game(difficulty: String) -> void:
	var game := Game.new()
	_swap(game)
	game.start("scrap_coast", difficulty, {"seed": randi() % 100000})
	game.leave.connect(func(where: String) -> void:
		if where == "again":
			start_game(difficulty)
		else:
			show_title())


func _swap(next: Control) -> void:
	if screen != null:
		screen.queue_free()
	screen = next
	add_child(screen)


func _quit() -> void:
	var audio := get_tree().root.get_node_or_null("Audio")
	if audio != null:
		audio.quit_game()
	else:
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		get_tree().root.get_node("Settings").toggle_fullscreen()
	elif event.is_action_pressed("back"):
		if screen is Game:
			screen.back_pressed()
		elif screen is Title and not screen.back_pressed():
			_quit()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _startup_ms < 0:
		_startup_ms = Time.get_ticks_msec()
	if _bench_left <= 0.0:
		return
	var now := Time.get_ticks_usec()
	if _bench_warmup > 0.0:
		_bench_warmup -= delta
	elif _last_usec > 0:
		_frames.append((now - _last_usec) / 1000.0)
		_bench_left -= delta
		if _bench_left <= 0.0:
			_report_bench()
	_last_usec = now


## Average and 95th-percentile frame time, then quit (stack/05-performance.md).
func _report_bench() -> void:
	_frames.sort()
	var avg := 0.0
	for f: float in _frames:
		avg += f
	avg /= _frames.size()
	var dropped := _frames.filter(func(f: float) -> bool: return f > 20.0).size()
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var memory_text := "%.0f MB" % memory if memory > 0.0 else "n/a in a release build"
	print("BENCH %d frames: average %.2f ms (%.0f fps), 95th percentile %.2f ms, %d dropped (over 20 ms); first screen after %d ms; memory %s, video memory %.0f MB" % [_frames.size(), avg, 1000.0 / avg, _frames[int(_frames.size() * 0.95)], dropped, _startup_ms, memory_text, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()


## --demo-key=value pairs; unknown ones are ignored so the launcher's own pass through.
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for arg in args:
		if not arg.begins_with("--demo-"):
			continue
		var pair := arg.trim_prefix("--demo-").split("=", true, 1)
		var key := pair[0]
		var value := pair[1] if pair.size() > 1 else ""
		match key:
			"play", "bench", "level":
				if value.is_valid_float():
					out[key] = value
			"screen", "text", "weapon", "sub", "difficulty":
				out[key] = value
	return out
