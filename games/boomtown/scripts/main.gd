extends Node
## Boomtown's screens: the title (level select) and a level (scripts/game.gd), and the
## keyboard shortcuts (Esc pauses a level or quits from the title; F11 is fullscreen;
## Q and E turn the map). Each shortcut has an on-screen button too.
##
## Demo arguments put the game in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line. Demo runs save
## progress to their own folder, never the player's.
##   --demo-level=N          start level N (1-based) instead of the title; one past the
##                           last level is the endless mode, two past is 500 Towns
##   --demo-town=N           with 500 Towns, which town (default 1)
##   --demo-play=SECONDS     the walkthrough bot plays that long first, instantly
##   --demo-screen=game|intro|pause|settings|results|live   what to show (default: game;
##                           live: the bot keeps building in real time);
##                           without --demo-level, "cover" shows the logo for the Arcade cover
##   --demo-tool=shop        select a tool
##   --demo-hover=X,Y        hover a cell, so its outline and info line show
##   --demo-turns=N          turn the map N quarter turns
##   --demo-text=large       large text for this run (not saved)
##   --demo-bench=SECONDS    measure frame times for that long, print them, quit

const Title := preload("res://scripts/ui/title.gd")
const Game := preload("res://scripts/game.gd")
const DB := preload("res://scripts/db.gd")

var screen: Control
## --bench: seconds left to measure, and what's been measured (stack/05-performance.md).
var _bench_left := 0.0
var _bench_warmup := 1.0
var _frames: Array = []
var _draws: Array = []
var _last_usec := 0
var _startup_ms := -1


const MUSIC := "building_a_city"


func _ready() -> void:
	get_tree().root.get_node("Audio").play_music(MUSIC)
	var args := parse_args(OS.get_cmdline_user_args())
	if args.get("text", "") == "large":
		get_tree().root.get_node("Settings").text_scale = 1.25   # for this run only; not saved
	if args.has("level"):
		var progress: Node = get_tree().root.get_node("Progress")
		progress.path = "user://demo_saves/progress.json"
		progress.load_progress()
		# One past the last level is the endless mode, two past is 500 Towns.
		var index := clampi(int(args.level) - 1, 0, DB.levels().size() + 1)
		show_level(index, int(args.get("town", "1")) if index == DB.levels().size() + 1 else 7)
		screen.board.rotate_view(int(args.get("turns", "0")))
		screen.demo(float(args.get("play", "0")), str(args.get("screen", "game")), str(args.get("tool", "")), args.get("hover", Vector2i(-99, -99)))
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
	print("BENCH %d frames: average %.2f ms (%.0f fps), 95th percentile %.2f ms, %d dropped (over 20 ms), board draw %.2f ms; first screen after %d ms; memory %s, video memory %.0f MB" % [_frames.size(), avg, 1000.0 / avg, _frames[int(_frames.size() * 0.95)], dropped, draw, _startup_ms, memory_text, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().root.get_node("Audio").quit_game()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		get_tree().root.get_node("Settings").toggle_fullscreen()
	elif screen is Game and event.is_action_pressed("undo"):
		screen.undo()
	elif screen is Game and event.is_action_pressed("turn_left"):
		screen.board.rotate_view(-1)
	elif screen is Game and event.is_action_pressed("turn_right"):
		screen.board.rotate_view(1)
	elif event.is_action_pressed("back"):
		if screen is Game:
			screen.toggle_pause()
		else:
			get_tree().root.get_node("Audio").quit_game()


func show_title() -> void:
	_swap(Title.new())
	screen.level_chosen.connect(show_level)
	screen.rebuild_requested.connect(show_title)


func show_level(index: int, seed_value: int = 0) -> void:
	_swap(Game.new())
	screen.start(index, seed_value)
	screen.finished.connect(_on_level_finished.bind(index))


func _on_level_finished(action: String, index: int) -> void:
	if index == DB.levels().size() + 1 and action in ["next", "retry"]:
		show_level(index)   # 500 Towns: whichever town the ladder is on now
		return
	match action:
		"next":
			show_level(index + 1)
		"retry":
			show_level(index)
		_:
			show_title()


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
			"level", "play", "turns", "bench", "town":
				if value.is_valid_float():
					out[key] = value
			"screen", "tool", "text":
				out[key] = value
			"hover":
				var xy := value.split(",")
				if xy.size() == 2 and xy[0].is_valid_int() and xy[1].is_valid_int():
					out.hover = Vector2i(xy[0].to_int(), xy[1].to_int())
	return out
