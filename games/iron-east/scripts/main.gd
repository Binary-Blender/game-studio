extends Node
## Iron East's screens: the title (scripts/ui/title.gd) and the railroad
## (scripts/game.gd), and the keyboard shortcuts (Esc: the menu, or quit from the title;
## F11: fullscreen; Space: pause; 1, 2, 3: speed). Each shortcut has an on-screen button.
##
## Demo arguments put the game in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line. Demo runs save to
## their own folder, never the player's.
##   --demo-play=SECONDS     start a railroad; the walkthrough bot plays that long first,
##                           instantly (0: a fresh railroad)
##   --demo-screen=game|pause|settings|report|bankrupt|live|event|flood|hidden|cards|books   what to show (default:
##                           game; live: the bot keeps playing in real time); without
##                           --demo-play, "cover" shows the logo for the Arcade cover
##   --demo-select=N         select line N (0-based); with --demo-screen=industry, town N
##   --demo-speed=N          0 (paused) to 3
##   --demo-text=large       large text for this run (not saved)
##   --demo-zoom=N           zoom to N (1 to 5), centred on the first town
##   --demo-bench=SECONDS    measure frame times for that long, print them, quit

const Title := preload("res://scripts/ui/title.gd")
const Game := preload("res://scripts/game.gd")

var screen: Control
## --bench: seconds left to measure, and what's been measured (stack/05-performance.md).
var _bench_left := 0.0
var _bench_warmup := 1.0
var _frames: Array = []
var _draws: Array = []
var _sims: Array = []
var _last_usec := 0
var _startup_ms := -1


## The owner's Suno theme, on a loop from the title on.
const MUSIC := "rail_of_light"


func _ready() -> void:
	get_tree().root.get_node("Audio").play_music(MUSIC)
	var args := parse_args(OS.get_cmdline_user_args())
	if args.get("text", "") == "large":
		get_tree().root.get_node("Settings").text_scale = 1.25   # for this run only; not saved
	if args.has("play"):
		var saves: Node = get_tree().root.get_node("Saves")
		saves.path = "user://demo_saves/railroad.json"
		saves.load_saves()
		show_game({}, 7)
		screen.speed = clampi(int(args.get("speed", "1")), 0, 3)
		screen._label_speed()
		screen.demo(float(args.play), str(args.get("screen", "game")), int(args.get("select", "-1")))
		if args.has("zoom"):
			# Close up on the busiest town (Philadelphia), for looking at the art.
			screen.board.zoom = clampf(float(args.zoom), screen.board.MIN_ZOOM, screen.board.MAX_ZOOM)
			screen.board.pan = Vector2.ZERO
			screen.board._place()
			screen.board.look_at_cell(Vector2(screen.world.city_cell(0)))
	else:
		show_title()
		if args.get("screen", "") == "cover":
			screen.cover_mode()
	_bench_left = float(args.get("bench", "0"))


func _process(delta: float) -> void:
	if _startup_ms < 0:
		_startup_ms = Time.get_ticks_msec()   # the first frame of the first screen
	if _bench_left <= 0.0:
		return
	var now := Time.get_ticks_usec()
	if _bench_warmup > 0.0:
		_bench_warmup -= delta
	elif _last_usec > 0:
		_frames.append((now - _last_usec) / 1000.0)
		_draws.append(screen.board.draw_usec / 1000.0 if screen is Game else 0.0)
		_sims.append(screen.sim_usec / 1000.0 if screen is Game else 0.0)
		if screen is Game and _frames.size() == 1:
			screen.board.layer_usec.clear()
		_bench_left -= delta
		if _bench_left <= 0.0:
			_report_bench()
	_last_usec = now


## Average and 95th-percentile frame time, and the board's share, then quit.
func _report_bench() -> void:
	_frames.sort()
	var avg := 0.0
	for f: float in _frames:
		avg += f
	avg /= _frames.size()
	var draw := 0.0
	for d: float in _draws:
		draw += d
	draw /= _draws.size()
	# With vsync on, frames land on 16.7 ms ticks; a frame over 20 ms is a dropped one.
	var dropped := _frames.filter(func(f: float) -> bool: return f > 20.0).size()
	# Godot reports memory only in debug builds; a release exe says 0, so say "n/a" and
	# measure it from Windows instead (stack/05-performance.md).
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var memory_text := "%.0f MB" % memory if memory > 0.0 else "n/a in a release build"
	var sim := 0.0
	for d: float in _sims:
		sim += d
	sim /= _sims.size()
	var layers := PackedStringArray()
	if screen is Game:
		for name: String in screen.board.layer_usec:
			layers.append("%s %.2f" % [name, screen.board.layer_usec[name] / 1000.0 / _frames.size()])
	print("BENCH layers (ms a frame): %s; rules %.2f ms (worst frame %.2f ms); board draw worst %.2f ms" % [", ".join(layers), sim, _sims.max(), _draws.max()])
	print("BENCH %d frames: average %.2f ms (%.0f fps), 95th percentile %.2f ms, %d dropped (over 20 ms), board draw %.2f ms; first screen after %d ms; memory %s, video memory %.0f MB" % [_frames.size(), avg, 1000.0 / avg, _frames[int(_frames.size() * 0.95)], dropped, draw, _startup_ms, memory_text, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().root.get_node("Audio").quit_game()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		get_tree().root.get_node("Settings").toggle_fullscreen()
	elif screen is Game and event.is_action_pressed("pause"):
		screen.toggle_speed_pause()
	elif screen is Game and event.is_action_pressed("speed_1"):
		screen.set_speed(1)
	elif screen is Game and event.is_action_pressed("speed_2"):
		screen.set_speed(2)
	elif screen is Game and event.is_action_pressed("speed_3"):
		screen.set_speed(3)
	elif event.is_action_pressed("back"):
		if screen is Game:
			screen.toggle_pause()
		else:
			get_tree().root.get_node("Audio").quit_game()


func _notification(what: int) -> void:
	# Leaving by closing the window still keeps the railroad (Audio quits after this).
	if what == NOTIFICATION_WM_CLOSE_REQUEST and screen is Game and screen.world != null and screen.phase != "bankrupt":
		get_tree().root.get_node("Saves").save_railroad(screen.world)


func show_title() -> void:
	_swap(Title.new())
	screen.chosen.connect(_on_title_choice)
	screen.rebuild_requested.connect(show_title)


func _on_title_choice(action: String) -> void:
	var saves: Node = get_tree().root.get_node("Saves")
	if action == "continue" and saves.has_railroad():
		show_game(saves.data.railroad.duplicate(true))
	else:
		show_game({})


func show_game(saved: Dictionary, seed_value: int = 0) -> void:
	_swap(Game.new())
	screen.start(saved, seed_value)
	screen.finished.connect(func(_action: String) -> void: show_title())


func _swap(next: Control) -> void:
	if screen != null:
		screen.queue_free()
	screen = next
	add_child(screen)


## Reads --demo-* arguments; anything else (or malformed) is ignored.
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for arg in args:
		if not arg.begins_with("--demo-") or not "=" in arg:
			continue
		var key := arg.trim_prefix("--demo-").get_slice("=", 0)
		var value := arg.get_slice("=", 1)
		match key:
			"play", "bench", "select", "speed", "zoom":
				if value.is_valid_float():
					out[key] = value
			"screen", "text":
				out[key] = value
	return out
