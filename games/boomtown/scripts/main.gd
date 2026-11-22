extends Node
## Boomtown's screens: the title (level select) and a level (scripts/game.gd), and the
## keyboard shortcuts (Esc pauses a level or quits from the title; F11 is fullscreen;
## Q and E turn the map). Each shortcut has an on-screen button too.
##
## Demo arguments put the game in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line. Demo runs save
## progress to their own folder, never the player's.
##   --demo-level=N          start level N (1-based) instead of the title
##   --demo-play=SECONDS     the walkthrough bot plays that long first, instantly
##   --demo-screen=game|intro|pause|settings|results   what to show (default: game);
##                           without --demo-level, "cover" shows the logo for the Arcade cover
##   --demo-tool=shop        select a tool
##   --demo-hover=X,Y        hover a cell, so its outline and info line show
##   --demo-turns=N          turn the map N quarter turns

const Title := preload("res://scripts/ui/title.gd")
const Game := preload("res://scripts/game.gd")
const DB := preload("res://scripts/db.gd")

var screen: Control


const MUSIC := "building_a_city"


func _ready() -> void:
	get_tree().root.get_node("Audio").play_music(MUSIC)
	var args := parse_args(OS.get_cmdline_user_args())
	if args.has("level"):
		var progress: Node = get_tree().root.get_node("Progress")
		progress.path = "user://demo_saves/progress.json"
		progress.load_progress()
		var index := clampi(int(args.level) - 1, 0, DB.levels().size() - 1)
		show_level(index, 7)
		screen.board.rotate_view(int(args.get("turns", "0")))
		screen.demo(float(args.get("play", "0")), str(args.get("screen", "game")), str(args.get("tool", "")), args.get("hover", Vector2i(-99, -99)))
	else:
		show_title()
		if args.get("screen", "") == "cover":
			screen.cover_mode()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		get_tree().root.get_node("Settings").toggle_fullscreen()
	elif screen is Game and event.is_action_pressed("turn_left"):
		screen.board.rotate_view(-1)
	elif screen is Game and event.is_action_pressed("turn_right"):
		screen.board.rotate_view(1)
	elif event.is_action_pressed("back"):
		if screen is Game:
			screen.toggle_pause()
		else:
			get_tree().quit()


func show_title() -> void:
	_swap(Title.new())
	screen.level_chosen.connect(show_level)


func show_level(index: int, seed_value: int = 0) -> void:
	_swap(Game.new())
	screen.start(index, seed_value)
	screen.finished.connect(_on_level_finished.bind(index))


func _on_level_finished(action: String, index: int) -> void:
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
			"level", "play", "turns":
				if value.is_valid_float():
					out[key] = value
			"screen", "tool":
				out[key] = value
			"hover":
				var xy := value.split(",")
				if xy.size() == 2 and xy[0].is_valid_int() and xy[1].is_valid_int():
					out.hover = Vector2i(xy[0].to_int(), xy[1].to_int())
	return out
