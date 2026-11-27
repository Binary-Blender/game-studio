extends RefCounted
## The Field guide (scripts/ui/guide.gd): every unit, terrain, building and commander on
## its page; each unit's strong and weak lines agree with the damage table; it fits the
## screen at both text sizes and the wheel scrolls it; the title's Field guide opens it and
## Back and Esc close it; the pause card's opens it over the battle, which stays paused and
## unchanged, and closing it brings the pause card back. Saves go to a test folder.

const Guide := preload("res://scripts/ui/guide.gd")
const Game := preload("res://scripts/game.gd")
const Title := preload("res://scripts/ui/title.gd")
const DB := preload("res://scripts/db.gd")
const Main := preload("res://scripts/main.gd")


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real_path: String = saves.path
	var real_campaign: String = saves.campaign_path
	saves.path = "user://test_saves/guide_battle.json"
	saves.campaign_path = "user://test_saves/guide_progress.json"
	saves.forget_battle()
	saves.reset_campaign()
	var rules := DB.rules()
	# The headless window isn't the game's: measure at 1280 x 720.
	var window: Window = t.get_tree().root
	var real_size := window.size
	window.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame

	# The title's Field guide opens it as a page of its own.
	t.check(main.screen is Title and main.screen.guide_button != null, "the title has a Field guide button")
	main.screen.guide_button.pressed.emit()
	await t.get_tree().process_frame
	var guide: Guide = main.screen
	t.check(guide is Guide and guide.tab == "win" and guide.standalone, "it opens the Field guide on How to win")
	t.check(_has_text(guide.content, "Destroy the enemy commander") and _has_text(guide.content, "Capture their headquarters"), "How to win says how to win")
	for heading: String in ["Scrap and income", "Capturing", "Building", "The forecast", "Undo", "Abilities and the meter", "Ranks", "Grades"]:
		t.check(_has_label(guide.content, heading), "How to win covers %s" % heading)
	t.check(_has_text(guide.content, "within par + 4 rounds"), "the grades' margin comes from the saves' grade()")

	# Units: all of them, with the damage table's strong and weak lines.
	_press(guide, "Units")
	t.check(guide.tab == "units", "Units opens its page")
	for u: Dictionary in rules.units:
		t.check(_has_label(guide.content, str(u.name)), "%s has a card" % u.name)
		for line: Array in Guide.unit_lines(rules, str(u.id)):
			t.check(_has_label(guide.content, str(line[0])), "%s's card shows: %s" % [u.name, line[0]])
	for u: Dictionary in rules.units:
		_check_lines(t, rules, str(u.id))
	# A few the table makes plain, as a player would read them.
	t.check(Guide.unit_lines(rules, "mender")[0][0] == "Can't attack.", "the mender can't attack")
	t.check(_has_text(guide.content, "Only Lancer, Flyer and Commander can hit it."), "the flyer says only lancers, flyers and commanders can hit it")
	t.check(_line_starting(rules, "brawler", "Can't hit: ") == "Can't hit: Flyer.", "ground units can't hit flyers")
	t.check(_line_starting(rules, "scout", "Strong against: ").begins_with("Strong against: Scavenger 7.5"), "the scout hunts scavengers first")
	t.check(_line_starting(rules, "scavenger", "Strong against: ").begins_with("Strong against: Lancer 5") and not _line_starting(rules, "scavenger", "Strong against: ").contains("Mender"), "the scavenger's light hits (3, 1.5) aren't called strong")
	var weakling := rules.duplicate(true)
	for other: String in weakling.damage.scavenger:
		weakling.damage.scavenger[other] = minf(float(weakling.damage.scavenger[other]), 2.0)
	t.check(Guide.unit_lines(weakling, "scavenger")[0][0].begins_with("Not built to fight"), "a unit with only light hits says it isn't built to fight")

	# Terrain and buildings: every ground in the rules.
	_press(guide, "Terrain")
	for ch: String in rules.terrain:
		t.check(_has_label(guide.content, str(rules.terrain[ch].name)), "Terrain lists %s" % rules.terrain[ch].name)
	t.check(_has_label(guide.content, "%d%%" % roundi(float(rules.terrain["#"].defence) * 100.0)), "with its cover")
	t.check(_has_label(guide.content, "Height"), "and explains height")
	_press(guide, "Buildings")
	for ch: String in rules.terrain:
		if rules.terrain[ch].has("building"):
			t.check(_has_label(guide.content, str(rules.terrain[ch].name)), "Buildings shows the %s" % rules.terrain[ch].name)
			t.check(_has_text(guide.content, "Pays %d scrap" % int(rules.income[str(rules.terrain[ch].building)])), "with its income")

	# Commanders: every one, a player's yet to join marked with its act only.
	_press(guide, "Commanders")
	for id: String in rules.commanders:
		var c: Dictionary = rules.commanders[id]
		t.check(_has_label(guide.content, str(c.name)) and _has_label(guide.content, str(c.ability_name)) and _has_label(guide.content, str(c.about)), "%s is there with %s" % [c.name, c.ability_name])
	var joins := Guide.join_acts()
	t.check(joins.get("vell") == 0 and joins.get("mira") == 1 and joins.get("okon") == 2 and joins.get("brann") == 3, "who joins in which act comes from the campaign's unlocks")
	t.check(not joins.has("grist") and not joins.has("sable") and not joins.has("marrow"), "the warlords are the enemy's")
	t.check(_has_label(guide.content, "Joins in act 2") and _has_label(guide.content, "Joins in act 3"), "commanders not yet unlocked say when they join")
	t.check(Guide.enemy_acts() == {"grist": 1, "sable": 2, "marrow": 3}, "each warlord's act comes from the missions' maps")

	# Fits the screen, and the wheel scrolls a long page.
	for entry: Array in Guide.TABS:
		guide.show_tab(entry[0])
		await _settle(t)
		t.check(_fits(guide), "%s fits 1280 x 720 (normal text)" % entry[1])
	guide.show_tab("units")
	await _settle(t)
	t.check(guide.scroll.get_v_scroll_bar().max_value > guide.scroll.size.y, "the Units page is longer than the screen")
	var over := guide.scroll.get_global_rect().get_center()
	for i in 3:
		_wheel(t, over, MOUSE_BUTTON_WHEEL_DOWN)
	await _settle(t)
	t.check(guide.scroll.scroll_vertical > 0, "the wheel scrolls it, over the cards too")
	guide.show_tab("terrain")
	t.check(guide.scroll.scroll_vertical == 0, "another page starts at its top")

	# Back returns to the title; so does Esc.
	guide.close_button.pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen is Title, "Back returns to the title")
	main.show_guide("commanders")
	await t.get_tree().process_frame
	t.check(main.screen is Guide and main.screen.tab == "commanders", "show_guide opens a chosen page")
	_esc(t)
	await t.get_tree().process_frame
	t.check(main.screen is Title, "Esc closes the guide (and doesn't quit)")

	# Large text: still fits, scrolling where it must.
	var settings: Node = t.get_tree().root.get_node("Settings")
	var real_scale: float = settings.text_scale
	settings.text_scale = 1.25
	main.show_guide()
	await t.get_tree().process_frame
	for entry: Array in Guide.TABS:
		main.screen.show_tab(entry[0])
		await _settle(t)
		t.check(_fits(main.screen), "%s fits 1280 x 720 (large text)" % entry[1])
	settings.text_scale = real_scale
	main.show_title()
	await t.get_tree().process_frame

	# Over a battle: from the pause card, the battle paused and unchanged throughout.
	main.show_game({})
	await t.get_tree().process_frame
	var game: Game = main.screen
	game.toggle_pause()   # Begin, past the briefing
	game.toggle_pause()   # the pause card
	t.check(game._pause_card != null and _has_button(game._pause_card, "Field guide"), "the pause card has a Field guide button")
	var before := JSON.stringify(game.battle.to_dict())
	var round_before: int = game.battle.round_number
	_press(game._pause_card, "Field guide")
	await t.get_tree().process_frame
	t.check(game._guide != null and game._guide.is_inside_tree() and not game._guide.standalone, "it opens the guide over the battle")
	t.check(game._pause_card != null and not game._pause_card.visible, "the pause card waits behind it, still pausing")
	t.check(game._guide.palette == game.board.theme(), "its swatches use the battle's palette")
	_press(game._guide, "Terrain")
	for i in 20:
		await t.get_tree().process_frame
		game._process(0.2)
	game.click_cell(game.battle.units[0].cell)
	game.end_turn_pressed()
	game.end_turn_pressed()
	t.check(game.picked == -1 and not game._player_turn() and game.battle.side == 0 and game.battle.round_number == round_before, "the battle stays paused under the guide")
	_esc(t)
	await t.get_tree().process_frame
	t.check(game._guide == null and main.screen == game, "Esc closes the guide, not the battle")
	t.check(game._pause_card != null and game._pause_card.visible, "and the pause card is back")
	game.open_guide("units")
	await t.get_tree().process_frame
	t.check(game._guide != null and game._guide.tab == "units", "open_guide opens a chosen page")
	game._guide.close_button.pressed.emit()
	await t.get_tree().process_frame
	t.check(game._guide == null and game._pause_card != null and game._pause_card.visible, "Close returns to the pause card")
	t.check(JSON.stringify(game.battle.to_dict()) == before, "the battle is exactly as it was")
	game.toggle_pause()
	t.check(game._pause_card == null and game._player_turn(), "Resume carries on")

	# Demo arguments.
	t.check(Main.parse_args(PackedStringArray(["--demo-screen=guide", "--demo-tab=units"])) == {"screen": "guide", "tab": "units"}, "--demo-screen=guide and --demo-tab parse")

	main.queue_free()
	await t.get_tree().process_frame
	window.size = real_size
	saves.forget_battle()
	saves.path = real_path
	saves.campaign_path = real_campaign
	saves.load_saves()
	for file: String in ["guide_battle.json", "guide_progress.json"]:
		for suffix in ["", ".bak", ".tmp"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_saves/" + file + suffix))


## Checks a unit's strong and weak lists against the damage table directly: the right
## numbers, hardest first, as many as there are (up to three; strong ones only from
## Guide.STRONG_MIN up), none left out that's harder than the last one named.
func _check_lines(t, rules: Dictionary, id: String) -> void:
	var dmg: Dictionary = rules.damage
	var ids: Array = rules.units.map(func(u: Dictionary) -> String: return str(u.id))
	var targets := ids.filter(func(x: String) -> bool: return x != id and x != "commander" and float(dmg[id][x]) >= Guide.STRONG_MIN)
	var attackers := ids.filter(func(x: String) -> bool: return x != id and x != "commander" and float(dmg[x][id]) > 0.0)
	for side: Array in [[Guide.strong_against(rules, id), targets, true], [Guide.weak_against(rules, id), attackers, false]]:
		var listed: Array = side[0]
		var pool: Array = side[1]
		var what := "strong against" if side[2] else "weak against"
		t.check(listed.size() == mini(3, pool.size()), "%s's %s names %d" % [id, what, mini(3, pool.size())])
		var ok := true
		for i in listed.size():
			var other: String = listed[i][0]
			var expect := float(dmg[id][other]) if side[2] else float(dmg[other][id])
			ok = ok and other in pool and is_equal_approx(float(listed[i][1]), expect)
			if i > 0:
				ok = ok and float(listed[i][1]) <= float(listed[i - 1][1])
		if not listed.is_empty():
			var least := float(listed[-1][1])
			for other: String in pool:
				var d := float(dmg[id][other]) if side[2] else float(dmg[other][id])
				if d > least + 0.001:
					ok = ok and listed.any(func(p: Array) -> bool: return p[0] == other)
		t.check(ok, "%s's %s matches the damage table (%s)" % [id, what, str(listed)])
	var misses := ids.filter(func(x: String) -> bool: return float(dmg[id][x]) <= 0.0)
	t.check(Guide.cant_hit(rules, id) == misses, "%s's can't-hit list matches the table" % id)


func _line_starting(rules: Dictionary, id: String, prefix: String) -> String:
	for line: Array in Guide.unit_lines(rules, id):
		if str(line[0]).begins_with(prefix):
			return str(line[0])
	return ""


## Everything on screen and nothing wider than its page.
func _fits(guide: Guide) -> bool:
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 720)).grow(1.0)
	var ok := screen.encloses(guide.close_button.get_global_rect()) and screen.encloses(guide.scroll.get_global_rect())
	for b: Button in guide.tab_buttons.values():
		ok = ok and screen.encloses(b.get_global_rect())
	return ok and guide.content.size.x <= guide.scroll.size.x + 1.0


func _settle(t) -> void:
	for i in 3:
		await t.get_tree().process_frame


func _wheel(t, at: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = at
		e.global_position = at
		e.factor = 1.0
		t.get_tree().root.push_input(e)


func _esc(t) -> void:
	var e := InputEventAction.new()
	e.action = "back"
	e.pressed = true
	t.get_tree().root.push_input(e)


static func _has_text(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text.contains(text):
			return true
	return false


static func _has_label(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return true
	return false


static func _has_button(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return true
	return false


static func _press(root: Node, text: String) -> void:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			(node as Button).pressed.emit()
			return
