extends RefCounted
## The prototype yard still builds and Howie can be met. World replaces this
## when the data-driven areas land.


func run(t) -> void:
	t.check(DB != null and Game != null and Audio != null, "autoloads exist")
	t.check(DB.config is Dictionary, "DB loaded")
	var main: Node3D = load("res://scripts/main.gd").new()
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main.interactables.size() == 4, "four things to interact with")
	main.player.auto_input = Vector2(1, -0.25)
	for i in 300:
		await t.get_tree().physics_frame
		if main._nearest.get("name", "") == "howie":
			break
	main.player.auto_input = Vector2.ZERO
	t.check(main._nearest.get("name", "") == "howie", "walking right reaches Howie")
	main.interact()
	for i in 40:
		if not main.dialogue.is_open():
			break
		main.interact()
		await t.get_tree().process_frame
	t.check(main.party == ["STAMP", "HOWIE"], "Howie joined the party")
	main.queue_free()
	await t.get_tree().process_frame


