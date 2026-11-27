extends Node
## Runs every tests/test_*.gd, as a scene so the game's autoloads exist exactly as in the game:
##   godot --headless --path games/<id> res://tests/run_tests.tscn   (or: npm run check)
## ONLY_TESTS=test_saves,test_art (in the environment) runs just those files.
##
## A test file extends RefCounted and has `func run(t) -> void` (it may await).
## Call t.check(ok, "what should be true") for each expectation. Use
## t.get_tree() for frames (await t.get_tree().process_frame) and add scenes
## under t (t.add_child(...)), not as the current scene.

var _failures := 0
var _count := 0
var _file := ""


## A test that awaits something that never comes must fail, not hang check.ps1.
const WATCHDOG_SEC := 900.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(WATCHDOG_SEC, true, false, true).timeout.connect(func():
		printerr("FAIL [%s]: still running after %d s, giving up" % [_file, WATCHDOG_SEC])
		get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	var files := []
	for name in DirAccess.get_files_at("res://tests"):
		if name.begins_with("test_") and name.ends_with(".gd"):
			files.append(name)
	var only := OS.get_environment("ONLY_TESTS")
	if only != "":
		var wanted := Array(only.split(",")).map(func(n: String) -> String: return n.strip_edges().trim_suffix(".gd") + ".gd")
		for n: String in wanted:
			if not n in files:
				check(false, "ONLY_TESTS names a test file that exists (%s)" % n)
		files = files.filter(func(n: String) -> bool: return n in wanted)
	files.sort()
	for name in files:
		_file = name
		var before := _failures
		var script: GDScript = load("res://tests/" + name)
		if script == null or not script.can_instantiate():
			# A parse error must fail the run, not hang it (the run used to wait forever).
			check(false, "%s loads (parse error?)" % name)
			print("%s: FAILED" % name)
			continue
		var test = script.new()
		await test.run(self)
		print("%s: %s" % [name, "ok" if _failures == before else "FAILED"])
	print("%d checks, %d failed" % [_count, _failures])
	get_tree().quit(1 if _failures else 0)


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failures += 1
		printerr("FAIL [%s]: %s" % [_file, what])
