extends RefCounted
## The starter scene works with the mouse: it loads, shows the game's name, the hero
## glides to a click but never leaves the screen, and demo arguments place it.
## Add a test_*.gd for every rule.


func run(t) -> void:
	var main: Node2D = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main.title.text == ProjectSettings.get_setting("application/config/name"), "the title shows the game's name")

	main.click_at(Vector2(200, 300))
	t.check(main.target == Vector2(200, 300) - main.HERO_SIZE / 2.0, "a click sets where the hero goes")
	main._process(10.0)
	t.check(main.hero.position == main.target, "the hero glides to the click")
	main.click_at(Vector2(-5000, -5000))
	t.check(main.target == Vector2.ZERO, "a click off the top-left stops at the edge")
	main.click_at(Vector2(99999, 99999))
	t.check(main.target == main.get_viewport_rect().size - main.HERO_SIZE, "a click off the bottom-right stops at the edge")

	# A real mouse event takes the same path as click_at().
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = Vector2(400, 400)
	main._unhandled_input(event)
	t.check(main.target == Vector2(400, 400) - main.HERO_SIZE / 2.0, "a left click moves the hero")

	main.apply_args(PackedStringArray(["--demo-at=100,200"]))
	t.check(main.hero.position == Vector2(100, 200), "--demo-at places the hero")
	main.apply_args(PackedStringArray(["--demo-at=oops", "--something-else"]))
	t.check(main.hero.position == Vector2(100, 200), "bad or unknown demo arguments change nothing")
	main.queue_free()
