extends SceneTree
## Plays tests/test_campaign.gd on its own (the walkthrough of every mission), for tuning
## the maps and their pars without the whole suite:
##   godot --headless --path . -s res://data/maps/src/playtest.gd [-- m02 m03 m04=m04b] [all]

var failures := 0


func _initialize() -> void:
	var test = load("res://tests/test_campaign.gd").new()
	var args := Array(OS.get_cmdline_user_args())
	if args.has("all"):
		# test_ai.gd's three settings
		args.erase("all")
		test.settings = [[0.35, 0.6], [0.45, 0.6], [0.35, 0.7]]
	# m02=m02b: play mission m02 on data/maps/m02b.json
	for arg: String in args.duplicate():
		if "=" in arg:
			args.erase(arg)
			test.maps[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
			args.append(arg.get_slice("=", 0))
	test.only = args
	await test.run(self)
	print("%d failed" % failures)
	quit(1 if failures else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: %s" % what)
