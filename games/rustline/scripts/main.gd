extends Node
## Rustline's screens: the title (scripts/ui/title.gd), the campaign (scripts/ui/campaign.gd),
## the skirmish screen (scripts/ui/skirmish.gd), the Field guide (scripts/ui/guide.gd; Esc
## closes it itself) and the battle (scripts/game.gd), and the keyboard shortcuts (Esc: step back, the menu,
## back to the title, or quit from the title; F11: fullscreen; Space: end turn; Z: undo a
## move; Q and E: turn the view). Each shortcut has an on-screen button.
##
## Demo arguments put the game in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line. Demo runs save to
## their own folder, never the player's.
##   --demo-play=ROUNDS     start a battle; the AI plays both sides that many rounds first
##                          (0: a fresh battle)
##   --demo-mission=ID      that battle is this campaign mission (else a skirmish)
##   --demo-size=SIZE       a skirmish on small|medium|large|outpost (else Outpost), with
##   --demo-style=STYLE     river|ridges|ruins|mixed, --demo-seed=N and
##   --demo-difficulty=D    calm|standard|hard, --demo-theme=rust|city|frost and
##   --demo-enemy=E         grist|sable|marrow; the demo's top fives get sample scores
##   --demo-screen=game|select|forecast|build|pause|briefing|settings|over|lost|live
##                          what to show (live: the AI plays both sides in real time);
##                          without --demo-play, "cover" shows the logo for the Arcade cover
##                          and "campaign" the campaign screen, "skirmish" the skirmish
##                          screen, "guide" the Field guide (with --demo-play: over the
##                          battle's pause card)
##   --demo-tab=TAB         the Field guide's page: win|units|terrain|buildings|commanders
##   --demo-won=N           the campaign with its first N missions won (demo saves only)
##   --demo-turn=N          turn the view N quarters
##   --demo-zoom=Z          zoom (1 to 3)
##   --demo-text=large      large text for this run (not saved)
##   --demo-bench=SECONDS   measure frame times for that long, print them, quit

const Title := preload("res://scripts/ui/title.gd")
const Campaign := preload("res://scripts/ui/campaign.gd")
const Skirmish := preload("res://scripts/ui/skirmish.gd")
const Game := preload("res://scripts/game.gd")
const Guide := preload("res://scripts/ui/guide.gd")
const Art := preload("res://scripts/art.gd")
const DB := preload("res://scripts/db.gd")

var screen: Control
## The skirmish screen's last choices, so it comes back as it was left.
var skirmish_choices := {}
## --bench: seconds left to measure, and what's been measured (stack/05-performance.md).
var _bench_left := 0.0
var _bench_warmup := 1.0
var _frames: Array = []
var _last_usec := 0
var _startup_ms := -1


func _ready() -> void:
	# Below this the battle's top bar and cards no longer fit (it scales up from 1280 x 720).
	get_window().min_size = Vector2i(1024, 576)
	Art.warm()   # every sprite loaded up front, so none loads mid-battle
	var args := parse_args(OS.get_cmdline_user_args())
	if args.get("text", "") == "large":
		get_tree().root.get_node("Settings").text_scale = 1.25   # for this run only; not saved
	if args.has("play") or args.has("won") or args.get("screen", "") in ["campaign", "skirmish"]:
		var saves: Node = get_tree().root.get_node("Saves")
		saves.path = "user://demo_saves/battle.json"
		saves.campaign_path = "user://demo_saves/campaign.json"
		saves.skirmish_path = "user://demo_saves/skirmish.json"
		saves.load_saves()
		saves.reset_campaign()
		saves.reset_scores()
		if args.has("size"):
			_demo_scores(str(args.size))
		var all := DB.missions()
		for i in mini(int(float(args.get("won", "0"))), all.size()):
			var m: Dictionary = all[i].mission
			saves.record_win(m, _commander_for(str(m.id)), int(m.get("par", {}).get("rounds", 10)) + 2, 1)
	if args.has("play"):
		var mission := str(args.get("mission", ""))
		if mission != "" and not DB.mission(mission).is_empty():
			start_mission(mission, _commander_for(mission), false)
		else:
			start_skirmish(_demo_skirmish(args), false)
		if args.get("screen", "") == "guide":
			screen.demo(int(float(args.play)), "pause")
			screen.open_guide(str(args.get("tab", "win")))
		else:
			screen.demo(int(float(args.play)), str(args.get("screen", "game")))
		if args.has("turn"):
			screen.board.turn_view(int(float(args.turn)))
		if args.has("zoom"):
			screen.board.set_zoom(float(args.zoom))
	else:
		show_title()
		if args.get("screen", "") == "cover":
			screen.cover_mode()
		elif args.get("screen", "") == "campaign":
			show_campaign(str(args.get("mission", "")))
		elif args.get("screen", "") == "skirmish":
			skirmish_choices = _demo_skirmish(args)
			show_skirmish()
		elif args.get("screen", "") == "guide":
			show_guide(str(args.get("tab", "win")))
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
			# With the pause card up, Esc resumes (the guide and Settings over it take
			# their own Esc), whatever was picked behind it.
			if screen._pause_card != null:
				screen.toggle_pause()
			elif screen.mode in ["move", "act", "build"]:
				screen.cancel()
			else:
				screen.toggle_pause()
		elif screen is Skirmish:
			skirmish_choices = screen.settings()   # as Back does
			show_title()
		elif screen is Campaign:
			show_title()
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
	match action:
		"continue":
			if saves.has_battle():
				show_game(saves.data.battle.duplicate(true))
		"campaign":
			show_campaign()
		"skirmish":
			show_skirmish()
		"guide":
			show_guide()


## The Field guide as a page of its own, open at `tab`; Back (or Esc) returns to the title.
func show_guide(tab := "win") -> void:
	var next := Guide.new()
	next.tab = tab
	_swap(next)
	screen.closed.connect(show_title)


## The campaign screen, with `mission` picked (else the furthest one open).
func show_campaign(mission := "") -> void:
	_swap(Campaign.new())
	get_tree().root.get_node("Audio").play_music("theme")
	if mission != "":
		screen.select(mission)
	screen.start_requested.connect(start_mission.bind(true))
	screen.back_requested.connect(show_title)


## The skirmish screen, with the choices it was left with.
func show_skirmish() -> void:
	var next := Skirmish.new()
	next.configure(skirmish_choices)
	_swap(next)
	get_tree().root.get_node("Audio").play_music("theme")
	screen.start_requested.connect(start_skirmish.bind(true))
	screen.back_requested.connect(func() -> void:
		skirmish_choices = screen.settings()
		show_title())


## A skirmish afresh (docs/skirmish.md): `settings` {"seed", "size" (or "outpost"), "style",
## "difficulty", "commander", "theme", "enemy"}; the map made from the seed in the theme
## (Outpost from its file, always rust), the player's commander at the rank the campaign
## gave them, the enemy commander (Grist unless chosen) at the difficulty's rank.
func start_skirmish(settings: Dictionary, brief := true) -> void:
	skirmish_choices = settings.duplicate()
	var commander := str(settings.get("commander", "vell"))
	var difficulty := str(settings.get("difficulty", "standard"))
	if not difficulty in DB.DIFFICULTIES:
		difficulty = "standard"
	var size := str(settings.get("size", "outpost"))
	var outpost := not size in DB.SKIRMISH_SIZES or size == "outpost"
	var kept := {"seed": 0 if outpost else int(settings.get("seed", 0)), "size": "outpost" if outpost else size,
		"style": "" if outpost else str(settings.get("style", "mixed")), "difficulty": difficulty,
		"theme": "rust" if outpost else DB.skirmish_theme(settings.get("theme", "rust")),
		"enemy": DB.skirmish_enemy(settings.get("enemy", "grist"))}
	var rank: int = get_tree().root.get_node("Saves").rank(commander)
	var options := {"commanders": [commander, str(kept.enemy)], "ranks": [rank, int(DB.difficulty(difficulty).rank)], "skirmish": kept}
	show_game({}, brief, DB.skirmish_map(int(kept.seed), str(kept.size), str(kept.style), str(kept.theme)), options)


## A campaign mission afresh: its map, `commander` at the rank they've earned, and the
## mission's id kept in the save.
func start_mission(mission: String, commander: String, brief := true) -> void:
	var m := DB.mission(mission)
	var map := DB.map(str(m.get("map", Game.SKIRMISH_MAP)))
	var enemy := str(map.get("commanders", ["vell", "grist"])[1])
	var rank: int = get_tree().root.get_node("Saves").rank(commander)
	var act := DB.act_index(mission)
	var enemy_rank := int(DB.campaign().acts[act].get("enemy_rank", 1)) if act >= 0 else 1
	enemy_rank = int(m.get("enemy_rank", enemy_rank))   # a mission may set its own
	var options := {"commanders": [commander, enemy], "ranks": [rank, enemy_rank], "mission": mission}
	show_game({}, brief, str(m.get("map", Game.SKIRMISH_MAP)), options)


## The mission's own commander, else the player's first unlocked one.
func _commander_for(mission: String) -> String:
	var m := DB.mission(mission)
	if m.get("commander") != null:
		return str(m.commander)
	return str(get_tree().root.get_node("Saves").unlocked_commanders()[0])


## A new battle (not a restart) opens with the briefing: what to do to win. A saved one
## comes back with its map (a skirmish's made again from its seed), commanders and
## mission. `map` is a map id or a map itself.
func show_game(saved: Dictionary, brief := true, map: Variant = Game.SKIRMISH_MAP, options := {}) -> void:
	_swap(Game.new())
	get_tree().root.get_node("Audio").play_music("battle")
	screen.start(saved, map, options)
	if saved.is_empty() and brief:
		screen.show_briefing()
	screen.finished.connect(_on_game_finished.bind(screen))


func _on_game_finished(action: String, game: Game) -> void:
	var mission: String = game.battle.mission
	match action:
		"restart":
			get_tree().root.get_node("Saves").forget_battle()
			if mission != "" and not DB.mission(mission).is_empty():
				start_mission(mission, str(game.battle.commanders[0]), false)
			else:
				start_skirmish(game.skirmish_settings(), false)
		"new_map":
			# A skirmish with the same choices on another seed (Play again, New map).
			get_tree().root.get_node("Saves").forget_battle()
			var settings := game.skirmish_settings()
			var before := int(settings.seed)
			while int(settings.seed) == before and str(settings.size) != "outpost":
				settings.seed = randi_range(1, Skirmish.MAX_SEED)
			start_skirmish(settings)
		"next":
			var next := DB.next_mission(mission)
			# A mission that lets the player choose a commander opens on the campaign screen.
			if next == "" or DB.mission(next).get("commander") == null:
				show_campaign(next if next != "" else mission)
			else:
				start_mission(next, str(DB.mission(next).commander))
		"campaign":
			show_campaign(mission)
		_:
			show_title()


func _swap(next: Control) -> void:
	if screen != null:
		screen.queue_free()
	screen = next
	add_child(screen)


## --demo-size and friends: a skirmish's settings (Outpost without --demo-size).
func _demo_skirmish(args: Dictionary) -> Dictionary:
	var out := {"seed": int(float(args.get("seed", "1"))), "size": str(args.get("size", "outpost")),
		"style": str(args.get("style", "mixed")), "difficulty": str(args.get("difficulty", "standard")), "commander": "vell",
		"theme": str(args.get("theme", "rust")), "enemy": str(args.get("enemy", "grist"))}
	return out


## Sample scores in the demo's top five for `size`, so the end card's table has company.
func _demo_scores(size: String) -> void:
	var saves: Node = get_tree().root.get_node("Saves")
	var samples := [[2150, 11, 2, "hard", "ridges", "frost", "marrow"], [1480, 14, 4, "standard", "river", "rust", "grist"], [1215, 15, 5, "standard", "ruins", "city", "sable"], [640, 19, 6, "calm", "mixed", "rust", "grist"]]
	for s: Array in samples:
		saves.record_skirmish(size, {"score": s[0], "rounds": s[1], "lost": s[2], "difficulty": s[3],
			"style": "" if size == "outpost" else s[4], "seed": 1000 + int(s[0]), "commander": "vell", "date": "2026-11-20",
			"theme": "rust" if size == "outpost" else s[5], "enemy": s[6]})


## Reads --demo-* arguments; anything else (or malformed) is ignored.
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for arg in args:
		if not arg.begins_with("--demo-") or not "=" in arg:
			continue
		var key := arg.trim_prefix("--demo-").get_slice("=", 0)
		var value := arg.get_slice("=", 1)
		match key:
			"play", "bench", "turn", "zoom", "won", "seed":
				if value.is_valid_float():
					out[key] = value
			"screen", "text", "mission", "size", "style", "difficulty", "theme", "enemy", "tab":
				out[key] = value
	return out
