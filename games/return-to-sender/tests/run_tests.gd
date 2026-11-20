extends SceneTree
## Smoke test: the yard builds, Stamp can walk to Howie, the talk runs to the
## end and Howie joins. Run headless:
##   godot --headless --path games/return-to-sender --script res://tests/run_tests.gd

var _failures := 0
var _count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_check(main.player != null and main.camera != null, "player and camera exist")
	_check(main.interactables.size() == 4, "four things to interact with (got %d)" % main.interactables.size())

	# Nothing in reach at the start, then walk right until Howie is.
	_check(main._nearest.get("name", "") == "", "nothing in reach at the depot door")
	main.player.auto_input = Vector2(1, -0.25)
	for i in 300:
		await physics_frame
		if main._nearest.get("name", "") == "howie":
			break
	main.player.auto_input = Vector2.ZERO
	_check(main._nearest.get("name", "") == "howie", "walking right reaches Howie")
	_check(main.player.position.distance_to(Vector3(7, 0, -1.2)) >= 1.29, "Stamp can't walk through Howie")

	main.interact()
	_check(main.dialogue.is_open() and main.player.frozen, "talking opens the dialogue and holds Stamp still")
	for i in 40:   # twice per line: finish typing, then next
		if not main.dialogue.is_open():
			break
		main.interact()
		await process_frame
	_check(not main.dialogue.is_open() and not main.player.frozen, "dialogue closes and Stamp can move again")
	_check(main.party == ["STAMP", "HOWIE"], "Howie joined the party")

	main.queue_free()
	await process_frame
	print("%d checks, %d failed" % [_count, _failures])
	quit(1 if _failures else 0)


func _check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + what)
