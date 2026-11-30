extends Node
## The Wren Palace's screens: the title (scripts/ui/title.gd) and the play screen
## (scripts/game.gd), and the keyboard shortcuts (Esc: close a card, the menu, or quit
## from the title; F11: fullscreen). Each shortcut has an on-screen button.
##
## Demo arguments put the game in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line. Demo runs save to
## their own folder, never the player's.
##   --demo-steps=N         a new story with the first N walkthrough actions played
##                          (scripts/story/walkthrough.gd); shows the play screen
##   --demo-screen=S        title|map|journal|menu|settings|confirm (with --demo-steps
##                          for the play screen's cards; confirm: the title's
##                          "Begin again?")
##   --demo-holding=ITEM    holding a carried thing, ready to use it
##   --demo-verbs=ID        the verb menu for a thing, open over the page
##   --demo-text=large      large text for this run (not saved)

const Style := preload("res://scripts/ui/style.gd")
const World := preload("res://scripts/story/world.gd")
const Walkthrough := preload("res://scripts/story/walkthrough.gd")
const Title := preload("res://scripts/ui/title.gd")
const Game := preload("res://scripts/game.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")

var screen: Control
var story: Dictionary
## The settings card over the title, while it's open.
var title_settings: Control


func _ready() -> void:
	get_window().min_size = Vector2i(1024, 600)
	story = World.load_story()
	var args := parse_args(OS.get_cmdline_user_args())
	if args.get("text", "") == "large":
		get_tree().root.get_node("Settings").text_scale = 1.25   # this run only; not saved
	if args.has("steps") or args.get("screen", "") == "confirm":
		var saves: Node = get_tree().root.get_node("Saves")
		saves.path = "user://demo_saves/story.json"
		saves.load_story()
	if args.has("steps"):
		var w := World.new(story)
		w.start()
		for i in mini(int(args.steps), Walkthrough.STEPS.size()):
			w.do_action(Walkthrough.STEPS[i])
		get_tree().root.get_node("Saves").save_story(w.to_dict())
		show_game(w)
		var game: Game = screen
		if args.has("holding"):
			game.set_holding(str(args.holding))
		match str(args.get("screen", "")):
			"map": game.show_map()
			"journal": game.show_journal()
			"menu": game.show_menu()
			"settings": game.show_settings()
		if args.has("verbs"):
			_demo_verbs.call_deferred(str(args.verbs))
		return
	show_title()
	if args.get("screen", "") == "confirm":
		var title: Title = screen
		title.has_story = true
		title.refresh()
		title.ask_begin_again()
	elif args.get("screen", "") == "settings":
		_title_choice("settings")


func _demo_verbs(id: String) -> void:
	await get_tree().process_frame
	var game: Game = screen
	get_viewport().warp_mouse(Vector2(900, 330))
	game.open_verbs(id)


## Demo arguments as {name: value}: "--demo-steps=4" -> {"steps": "4"}.
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for arg in args:
		if arg.begins_with("--demo-") and arg.contains("="):
			out[arg.trim_prefix("--demo-").get_slice("=", 0)] = arg.get_slice("=", 1)
	return out


func _swap(next: Control) -> void:
	if screen != null:
		screen.queue_free()
	screen = next
	add_child(next)


func show_title() -> void:
	var title := Title.new()
	title.has_story = get_tree().root.get_node("Saves").has_story()
	title.chosen.connect(_title_choice)
	_swap(title)
	get_tree().root.get_node("Audio").play_music("theme")


func _title_choice(what: String) -> void:
	match what:
		"continue":
			var w := World.new(story)
			if w.from_dict(get_tree().root.get_node("Saves").story):
				show_game(w)
			else:
				new_story()
		"begin":
			new_story()
		"settings":
			title_settings = SettingsPanel.new()
			title_settings.theme = Style.theme()
			title_settings.closed.connect(func(rebuild: bool) -> void:
				title_settings = null
				if rebuild:
					show_title())
			screen.add_child(title_settings)
		"quit":
			get_tree().root.get_node("Audio").quit_game()


func new_story() -> void:
	var w := World.new(story)
	w.start()
	get_tree().root.get_node("Saves").save_story(w.to_dict())
	show_game(w)


func show_game(w: World) -> void:
	var game := Game.new()
	_swap(game)
	game.start(w)
	game.to_title.connect(show_title)
	if w.ended != "":
		game.show_end()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		get_tree().root.get_node("Settings").toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("back"):
		get_viewport().set_input_as_handled()
		if screen is Game:
			(screen as Game).back()
		elif screen is Title:
			var title: Title = screen
			if title_settings != null:
				return   # the settings card closes itself
			if title.confirm != null:
				title.close_confirm()
			else:
				get_tree().root.get_node("Audio").quit_game()
