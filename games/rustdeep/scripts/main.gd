extends Node
## Rustdeep's 0.1 prototype: straight into one fight (scripts/game.gd). Restart builds
## a fresh one; Quit closes the game.
##
## Demo arguments put the fight in a known state for recorded frames
## (stack/07-testing-and-qa.md), after the `--` on the command line:
##   --demo-seed=N          the fight's seed (else 1)
##   --demo-time=SECONDS    let the crew fight on its own that long first
##   --demo-control=N       drive crew robot N (1-3)
##   --demo-stance=S        every robot on aggressive|defensive|hold|follow
##   --demo-aim=ABILITY     the driven robot (else the first) aims that ability
##   --demo-mouse=X,Y       pretend the mouse is there (hover card, aim preview)
##   --demo-paused          pause the fight
##   --demo-menu            open the menu
##   --demo-zoom=Z          camera zoom (8 to 20; smaller is closer)
##   --demo-cover           no HUD (the Arcade cover)
##   --demo-bench=SECONDS   measure frame times for that long, print them, quit

const Game := preload("res://scripts/game.gd")
const Unit := preload("res://scripts/sim/unit.gd")

var game: Game
var seed := 1
var _bench_left := 0.0
var _bench_warm := 1.0
var _frames: Array = []
var _last_usec := 0


func _ready() -> void:
	get_window().min_size = Vector2i(1024, 576)
	var args := parse_args(OS.get_cmdline_user_args())
	seed = int(args.get("seed", "1"))
	new_fight()
	apply_args(args)


func new_fight() -> void:
	if game != null:
		game.queue_free()
	game = Game.new()
	add_child(game)
	game.start(seed)
	game.quit_requested.connect(func(): get_tree().quit())
	game.restart_requested.connect(func():
		seed += 1
		new_fight())


static func parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a: String in args:
		if a.begins_with("--demo-"):
			var kv := a.trim_prefix("--demo-").split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return out


func apply_args(args: Dictionary) -> void:
	if args.has("stance"):
		var s := Unit.STANCE_NAMES.map(func(n: String) -> String: return n.to_lower()).find(args["stance"])
		if s >= 0:
			game.set_stance(-1, s)
	if args.has("time"):
		game.sim.run_for(float(args["time"]))
		game.sim.events.clear()
	if args.has("control"):
		var i := clampi(int(args["control"]) - 1, 0, 2)
		game.toggle_control(i)
	if args.has("zoom"):
		game.world.set_zoom(float(args["zoom"]))
	if args.has("mouse"):
		var xy: PackedStringArray = args["mouse"].split(",")
		if xy.size() == 2:
			game.mouse_override = Vector2(float(xy[0]), float(xy[1]))
	if args.has("aim"):
		var u: Unit = game.sim.controlled() if game.sim.controlled() else game.sim.crew()[0]
		for c: Unit in game.sim.crew():
			if args["aim"] in c.abilities:
				u = c
		game.ability_pressed(u, args["aim"])
	if args.has("paused"):
		game.toggle_pause()
	if args.has("cover"):
		game.hud.visible = false
		game.overlay.visible = false
		# Frame the fight: halfway between the crew and the enemy.
		var crew := Vector2.ZERO
		for u: Unit in game.sim.crew():
			crew += u.pos / 3.0
		var foes := Vector2.ZERO
		var enemies: Array = game.sim.enemies()
		for e: Unit in enemies:
			foes += e.pos / enemies.size()
		var mid := (crew + foes) / 2.0 if enemies.size() else crew
		game.world.hold_camera = true
		game.world.look = Vector3(mid.x, 0, mid.y)
	if args.has("menu"):
		game.hud.toggle_menu()
	# The camera starts where the fight is, not easing in from the room's middle.
	game.world.sync(0.0, [])
	if not game.world.hold_camera:
		game.world.look = game.world.focus
	if args.has("bench"):
		_bench_left = float(args["bench"])
		Engine.max_fps = 0


func _process(_delta: float) -> void:
	if _bench_left <= 0.0:
		return
	var now := Time.get_ticks_usec()
	if _last_usec > 0:
		if _bench_warm > 0.0:
			_bench_warm -= (now - _last_usec) / 1e6
		else:
			_frames.append((now - _last_usec) / 1000.0)
			_bench_left -= (now - _last_usec) / 1e6
			if _bench_left <= 0.0:
				_report()
	_last_usec = now


func _report() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var total := 0.0
	var dropped := 0
	for f: float in _frames:
		total += f
		if f > 20.0:
			dropped += 1
	print("bench: %d frames, average %.2f ms, 95th percentile %.2f ms, %d dropped (over 20 ms)" % [
		_frames.size(), total / _frames.size(), sorted[int(sorted.size() * 0.95)], dropped])
	get_tree().quit()
