extends Node
## Rustline's screens: the title (scripts/ui/title.gd) and the battle (scripts/game.gd),
## and the keyboard shortcuts (Esc: step back, the menu, or quit from the title; F11:
## fullscreen; Space: end turn; Z: undo a move; Q and E: turn the view). Each shortcut has
## an on-screen button.
##
## Demo arguments put the game in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line. Demo runs save to
## their own folder, never the player's.
##   --demo-play=ROUNDS     start a battle; the AI plays both sides that many rounds first
##                          (0: a fresh battle)
##   --demo-screen=game|select|forecast|build|pause|briefing|settings|over|live   what to show
##                          (live: the AI plays both sides in real time); without
##                          --demo-play, "cover" shows the logo for the Arcade cover
##   --demo-turn=N          turn the view N quarters
##   --demo-zoom=Z          zoom (1 to 3)
##   --demo-text=large      large text for this run (not saved)
##   --demo-bench=SECONDS   measure frame times for that long, print them, quit

const Title := preload("res://scripts/ui/title.gd")
const Game := preload("res://scripts/game.gd")
const Art := preload("res://scripts/art.gd")

var screen: Control
## --bench: seconds left to measure, and what's been measured (stack/05-performance.md).
var _bench_left := 0.0
var _bench_warmup := 1.0
var _frames: Array = []
var _last_usec := 0
var _startup_ms := -1


func _ready() -> void:
	Art.warm()   # every sprite loaded up front, so none loads mid-battle
	var args := parse_args(OS.get_cmdline_user_args())
	if args.get("text", "") == "large":
		get_tree().root.get_node("Settings").text_scale = 1.25   # for this run only; not saved
	if args.has("play"):
		var saves: Node = get_tree().root.get_node("Saves")
		saves.path = "user://demo_saves/battle.json"
		saves.load_saves()
		show_game({}, false)
		screen.demo(int(float(args.play)), str(args.get("screen", "game")))
		if args.has("turn"):
			screen.board.turn_view(int(float(args.turn)))
		if args.has("zoom"):
			screen.board.set_zoom(float(args.zoom))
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
		_bench_left -= delta
		if _bench_left <= 0.0:
			_report_bench()
	_last_usec = now


## Average and 95th-percentile frame time, then quit.
func _report_bench() -> void:
	_frames.sort()
	var avg := 0.0
	for f: float in _frames:
		avg += f
	avg /= _frames.size()
	# With vsync on, frames land on 16.7 ms ticks; a frame over 20 ms is a dropped one.
	var dropped := _frames.filter(func(f: float) -> bool: return f > 20.0).size()
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var memory_text := "%.0f MB" % memory if memory > 0.0 else "n/a in a release build"
	print("BENCH %d frames: average %.2f ms (%.0f fps), 95th percentile %.2f ms, %d dropped (over 20 ms); first screen after %d ms; memory %s, video memory %.0f MB" % [_frames.size(), avg, 1000.0 / avg, _frames[int(_frames.size() * 0.95)], dropped, _startup_ms, memory_text, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		get_tree().root.get_node("Settings").toggle_fullscreen()
	elif screen is Game and event.is_action_pressed("end_turn"):
		screen.end_turn_pressed()
	elif screen is Game and event.is_action_pressed("undo"):
		screen.undo_pressed()
	elif screen is Game and event.is_action_pressed("turn_left"):
		screen.board.turn_view(-1)
	elif screen is Game and event.is_action_pressed("turn_right"):
		screen.board.turn_view(1)
	elif event.is_action_pressed("back"):
		if screen is Game:
			if screen.mode in ["move", "act", "build"]:
				screen.cancel()
			else:
				screen.toggle_pause()
		else:
			get_tree().root.get_node("Audio").quit_game()


func _notification(what: int) -> void:
	# Leaving by closing the window still keeps the battle.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and screen is Game and screen.battle != null and screen.auto_player == null:
		get_tree().root.get_node("Saves").save_battle(screen.battle)


func show_title() -> void:
	_swap(Title.new())
	get_tree().root.get_node("Audio").play_music("theme")
	screen.chosen.connect(_on_title_choice)
	screen.rebuild_requested.connect(show_title)


func _on_title_choice(action: String) -> void:
	var saves: Node = get_tree().root.get_node("Saves")
	if action == "continue" and saves.has_battle():
		show_game(saves.data.battle.duplicate(true))
	else:
		show_game({})


## A new battle (not a restart) opens with the briefing: what to do to win.
func show_game(saved: Dictionary, brief := true) -> void:
	_swap(Game.new())
	get_tree().root.get_node("Audio").play_music("battle")
	screen.start(saved)
	if saved.is_empty() and brief:
		screen.show_briefing()
	screen.finished.connect(func(action: String) -> void:
		if action == "restart":
			get_tree().root.get_node("Saves").forget_battle()
			show_game({}, false)
		else:
			show_title())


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
			"play", "bench", "turn", "zoom":
				if value.is_valid_float():
					out[key] = value
			"screen", "text":
				out[key] = value
	return out
