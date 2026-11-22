extends RefCounted
## The starter scene works: it loads, shows the game's name, the hero moves but never
## leaves the screen, and demo arguments place it. Add a test_*.gd for every rule.


func run(t) -> void:
	var main: Node2D = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main.title.text == ProjectSettings.get_setting("application/config/name"), "the title shows the game's name")
	var start: Vector2 = main.hero.position
	main.move_hero(Vector2(50, 0))
	t.check(main.hero.position.x == start.x + 50, "the hero moves right")
	main.move_hero(Vector2(-100000, -100000))
	t.check(main.hero.position == Vector2.ZERO, "the hero stops at the top-left edge")
	main.move_hero(Vector2(100000, 100000))
	t.check(main.hero.position == main.get_viewport_rect().size - main.HERO_SIZE, "the hero stops at the bottom-right edge")

	main.apply_args(PackedStringArray(["--demo-at=100,200"]))
	t.check(main.hero.position == Vector2(100, 200), "--demo-at places the hero")
	main.apply_args(PackedStringArray(["--demo-at=oops", "--something-else"]))
	t.check(main.hero.position == Vector2(100, 200), "bad or unknown demo arguments change nothing")
	main.queue_free()
