extends RefCounted
## The Blender art (art/units/, art/structures/) and how the board uses it: every robot
## from both sides and four headings (and each commander's own model), every structure from four sides with its flag (and
## the HQ's star), robots turning to face where they move and attack, artillery shells
## that land before their target blows up, the map themes (the city's and the frost's
## palettes and scenery, the frost's snowfall), and the sounds a battle plays.

const Art := preload("res://scripts/art.gd")
const Board := preload("res://scripts/board.gd")
const Battle := preload("res://scripts/rules/battle.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")


func run(t) -> void:
	var rules := DB.rules()
	var missing := 0
	for unit: Dictionary in rules.units:
		for side in 2:
			for heading in 4:
				var sprite := Art.unit(str(unit.id), side, heading)
				if sprite.is_empty() or sprite.texture == null:
					missing += 1
	t.check(missing == 0, "every robot has a sprite for both sides and four headings (%d missing)" % missing)
	missing = 0
	for id: String in rules.commanders:
		for side in 2:
			for heading in 4:
				var sprite := Art.unit("commander_" + id, side, heading)
				if sprite.is_empty() or sprite.texture == null:
					missing += 1
	t.check(missing == 0, "every commander has its own sprite for both sides and four headings (%d missing)" % missing)
	t.check(Art.unit_type("commander", "nobody") == "commander" and Art.unit_type("scout", "vell") == "scout", "a commander without its own art draws as the generic one; other units by type")
	t.check(Art.unit("nothing", 0, 0).is_empty(), "an unknown robot has no sprite (the board draws its shape)")
	for kind: String in ["hq", "factory", "yard", "ruins"]:
		var ok := true
		for turn in 4:
			var s := Art.structure(kind, turn, turn)
			ok = ok and not s.is_empty() and s.texture != null
			if kind != "ruins":
				ok = ok and s.flag != Vector2.INF
		t.check(ok, "%s has a sprite from all four sides%s" % [kind, "" if kind == "ruins" else ", with its flag"])
	t.check(Art.structure("hq", 0).star != Vector2.INF and Art.structure("factory", 0).star == Vector2.INF, "only the headquarters carries the star")
	var sable_missing := 0
	for side in 2:
		for heading in 4:
			var sprite := Art.unit("commander_sable", side, heading)
			if sprite.is_empty() or sprite.texture == null:
				sable_missing += 1
	t.check(sable_missing == 0, "Sable has her own sprite for both sides and four headings (%d missing)" % sable_missing)

	# Themes: every palette has every colour the board asks for; rust is act one's look.
	var source := FileAccess.get_file_as_string("res://scripts/board.gd")
	var keys := {}
	var re := RegEx.create_from_string("_c\\(\"(\\w+)\"\\)")
	for m: RegExMatch in re.search_all(source):
		keys[m.get_string(1)] = true
	var gaps: Array = []
	for name: String in Style.THEMES:
		for key: String in keys:
			if not Style.theme_colours(name).has(key) or not Style.theme_colours(name)[key] is Color:
				gaps.append("%s.%s" % [name, key])
	t.check(keys.size() >= 15 and gaps.is_empty() and Style.THEMES.has("frost"), "every theme's palette (rust, city, frost) has each of the board's %d colours (missing: %s)" % [keys.size(), gaps])
	var rust := Style.theme_colours("rust")
	t.check(rust.ground == Style.GROUND and rust.water == Style.WATER and rust.road == Style.ROAD and rust.rubble == Style.RUBBLE, "the rust theme keeps act one's colours")
	t.check(Style.theme_colours("nonsense") == rust, "an unknown theme draws as rust")
	t.check(rust.mark == Color(1, 1, 1, 0.85) and Style.theme_colours("city").mark == rust.mark and rust.face.a == 0.0, "rust and the city keep the white hover outline and path, and no rock faces")
	var city := Style.theme_colours("city")
	t.check(city.ground != rust.ground and city.road.v < city.ground.v and city.water.v < city.ground.v, "the city is its own: asphalt streets and dark water below the concrete")
	var readable := true
	for c: Color in [Style.TEAM[0], Style.TEAM[1], Style.MOVE, Style.ATTACK]:
		readable = readable and absf(c.s - city.ground.s) > 0.4
	t.check(readable, "the sides' colours and the lit tiles stand out on the city's grey (saturation)")
	var city_ok := true
	for kind: String in ["ruins_city", "yard_city"]:
		for turn in 4:
			var s := Art.structure(kind, turn, turn)
			city_ok = city_ok and not s.is_empty() and s.texture != null
			if kind == "yard_city":
				city_ok = city_ok and s.flag != Vector2.INF
	t.check(city_ok and Art.has_structure("ruins_city"), "the city's ruined blocks and car lots have sprites from all four sides")
	# The frost: snow (light, nearly grey) over black water, packed-snow roads below it,
	# rock on the block faces; the sides, the lit tiles and the hover outline stand out.
	var frost := Style.theme_colours("frost")
	t.check(frost.ground.v > 0.75 and frost.ground.s < 0.15 and frost.water.v < 0.15 and frost.road.v < frost.ground.v - 0.1 and frost.face.a > 0.5, "the frost is its own: pale snow, black water, darker packed-snow roads, rock faces")
	var frost_readable := true
	for c: Color in [Style.TEAM[0], Style.TEAM[1], Style.MOVE, Style.ATTACK]:
		frost_readable = frost_readable and absf(c.s - frost.ground.s) > 0.4
		# A lit tile (the colour at its fill over the snow) still differs from the snow.
		var lit: Color = frost.ground.lerp(c, 0.3)
		frost_readable = frost_readable and absf(lit.h - frost.ground.h) + absf(lit.s - frost.ground.s) + absf(lit.v - frost.ground.v) > 0.15
	t.check(frost_readable, "the sides' colours and the lit tiles stand out on the snow")
	t.check(frost.ground.v - frost.mark.v > 0.5 and frost.mark.a >= 0.8, "on the snow the hover outline and the path turn dark")
	var frost_ok := true
	for kind: String in ["ruins_frost", "yard_frost"]:
		for design in 4 if kind == "ruins_frost" else 2:
			for turn in 4:
				var s := Art.structure(kind, turn, design)
				frost_ok = frost_ok and not s.is_empty() and s.texture != null and (s.texture as Texture2D).resource_path.get_file() == "%s_%d_%d.png" % [kind, design, turn]
				if kind == "yard_frost":
					frost_ok = frost_ok and s.flag != Vector2.INF
	t.check(frost_ok, "the frost's four wrecks and two scrapyards (with their flags) have sprites from all four sides")
	# Marrow: her own model in both colours from four headings, bigger than every other
	# commander, yet inside her canvas (nothing cut off at its edges).
	var marrow_ok := true
	var tallest := 0.0
	for id: String in ["vell", "mira", "brann", "grist", "sable"]:
		for heading in 4:
			tallest = maxf(tallest, float(Art.unit("commander_" + id, 0, heading).top))
	var marrow_top := 0.0
	for side in 2:
		for heading in 4:
			var sprite := Art.unit("commander_marrow", side, heading)
			marrow_ok = marrow_ok and not sprite.is_empty() and sprite.texture != null
			if not marrow_ok:
				continue
			marrow_top = maxf(marrow_top, float(sprite.top))
			var img: Image = (sprite.texture as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			var w := img.get_width()
			var h := img.get_height()
			for x in w:
				marrow_ok = marrow_ok and img.get_pixel(x, 0).a < 0.1
			for y in h:
				marrow_ok = marrow_ok and img.get_pixel(0, y).a < 0.1 and img.get_pixel(w - 1, y).a < 0.1
	t.check(marrow_ok and marrow_top > tallest and marrow_top < float(Art.unit("commander_marrow", 0, 0).anchor.y) - 20.0, "Marrow has her own sprite for both sides and four headings, taller than the others (bar Okon's mast: %.0f vs %.0f px) and inside her canvas" % [marrow_top, tallest])

	# Facing.
	t.check(Board.dir_index(Vector2i(2, 1)) == 0 and Board.dir_index(Vector2i(0, 3)) == 1 and Board.dir_index(Vector2i(-1, 0)) == 2 and Board.dir_index(Vector2i(1, -4)) == 3, "directions round to the longer axis")
	var battle := Battle.new()
	battle.setup(DB.map("outpost"), rules)
	var board := Board.new()
	board.battle = battle
	t.add_child(board)
	board.fit(Rect2(0, 0, 1280, 720))
	var mine: Dictionary = battle.units[0]
	for u: Dictionary in battle.units:
		if int(u.side) == 0 and str(u.type) == "brawler":
			mine = u
	var their_hq := Vector2i.ZERO
	for b: Dictionary in battle.buildings:
		if str(b.kind) == "hq" and int(b.owner) == 1:
			their_hq = b.cell
	t.check(board.facing_of(mine) == Board.dir_index(their_hq - mine.cell), "before moving, a robot faces the enemy's headquarters")
	var c: Vector2i = mine.cell
	board.animate_move(int(mine.id), [c, c + Vector2i(1, 0), c + Vector2i(1, 1)])
	t.check(board.facing_of(mine) == 0, "while moving, it faces along the step it's on")
	board.skip_animations()
	t.check(board.facing_of(mine) == 1, "after moving, it faces the way it went last")

	# An artillery shot: the shell flies before the hit lands and the target blows up.
	var target := c + Vector2i(0, -3)
	board.animate_attack(int(mine.id), target, target, 5, 0, c, true)
	t.check(board.busy(), "a shell in the air keeps the board busy (the next action waits)")
	t.check(board.facing_of(mine) == 3, "the shooter turns to its target")
	board.animate_wreck(target, {"id": -99, "type": "scout", "side": 1, "cell": target, "hp": 10, "done": false})
	t.check(float(board._wrecks[-1].t) < 0.0 and not board._wrecks[-1].ghost.is_empty(), "the target blows up when the shell lands, and stands until then")
	for i in 60:
		await t.get_tree().process_frame
		if not board.busy():
			break
	t.check(not board.busy(), "and the shell lands")
	for i in 30:
		await t.get_tree().process_frame
	t.check(board._wrecks.is_empty() or board._wrecks.all(func(w: Dictionary) -> bool: return float(w.t) >= 0.0), "then it's gone")

	# Undo turns a unit back the way it faced.
	var before := board.facing_of(mine)
	board.animate_move(int(mine.id), [mine.cell, mine.cell + Vector2i(-1, 0)])
	board.skip_animations()
	t.check(board.facing_of(mine) == 2, "a move turns it")
	board.undo_facing(int(mine.id))
	t.check(board.facing_of(mine) == before, "Undo turns it back")

	# A click on the top of a tall robot's head picks it.
	var vell: Dictionary = battle.units[0]
	for u: Dictionary in battle.units:
		if str(u.type) == "commander" and int(u.side) == 0:
			vell = u
	var head := board.unit_point(vell) + Vector2(0, -board.unit_height(vell) + 2.0)
	t.check(board.cell_at(head) == vell.cell, "a click on the top of Vell's head picks Vell")
	# The board draws each side's commander with its own model.
	var heading := posmod(board.facing_of(vell) + board.rotation_steps, 4)
	var own_ok := true
	for id: String in rules.commanders:
		battle.commanders[0] = id
		own_ok = own_ok and board.unit_sprite(vell).texture == Art.unit("commander_" + id, 0, heading).texture
		own_ok = own_ok and is_equal_approx(board.unit_height(vell), maxf(board.half * 0.7, float(Art.unit("commander_" + id, 0, heading).top) * board.half / float(Art.unit("commander_" + id, 0, heading).half_tile_px) * Board.UNIT_SCALE))
	t.check(own_ok, "the board draws (and sizes the click box of) a commander with its own sprite")
	battle.commanders[0] = "nobody"
	t.check(board.unit_sprite(vell).texture == Art.unit("commander", 0, heading).texture, "and one without art with the generic commander")
	board.reset_battle()
	t.check(board.facing.is_empty(), "a new battle forgets which way the last one's units faced")
	t.check(board.theme() == "rust" and board.scenery("ruins") == "ruins" and board.scenery("yard") == "yard", "a map without a theme is rust, with act one's ruins and yards")
	board.queue_free()

	# A city map: the board draws its ruins as ruined blocks and its yards as car lots.
	var city_map := DB.map("outpost").duplicate(true)
	city_map["theme"] = "city"
	var city_battle := Battle.new()
	city_battle.setup(city_map, rules)
	var city_board := Board.new()
	city_board.battle = city_battle
	t.add_child(city_board)
	city_board.fit(Rect2(0, 0, 1280, 720))
	t.check(city_board.theme() == "city" and city_board.scenery("ruins") == "ruins_city" and city_board.scenery("yard") == "yard_city" and city_board.scenery("hq") == "hq", "on a city map the board draws ruined blocks and car lots (buildings stay)")
	var ruin := Vector2i(-1, -1)
	for y in city_battle.height:
		for x in city_battle.width:
			if city_battle.tile(Vector2i(x, y)) == "#" and ruin.x < 0:
				ruin = Vector2i(x, y)
	var sprite := Art.structure(city_board.scenery("ruins"), city_board.rotation_steps, absi(ruin.x * 7 + ruin.y * 13))
	t.check(ruin.x >= 0 and not sprite.is_empty() and (sprite.texture as Texture2D).resource_path.get_file().begins_with("ruins_city_"), "a ruin on a city map is drawn with a city sprite")
	t.check(not city_board.snowing(), "no snow falls on the city")
	await t.get_tree().process_frame
	city_board.queue_free()

	# A small frost map: a frozen pond, a road, rubble, ruins, a yard and the two HQs.
	var frost_map := {
		"name": "Frost test", "theme": "frost",
		"tiles": ["H=..~~..", "..#.~~:.", "=====b==", ".:..~~#.", "Y...~~.H"],
		"heights": ["00000000", "01100000", "00000000", "00000110", "00000000"],
		"buildings": [{"cell": [0, 0], "owner": 0}, {"cell": [7, 4], "owner": 1}, {"cell": [0, 4], "owner": -1}],
		"units": [{"type": "commander", "side": 0, "cell": [1, 0]}, {"type": "commander", "side": 1, "cell": [6, 4]}],
		"commanders": ["vell", "marrow"],
	}
	var frost_battle := Battle.new()
	frost_battle.setup(frost_map, rules)
	var frost_board := Board.new()
	frost_board.battle = frost_battle
	t.add_child(frost_board)
	frost_board.fit(Rect2(0, 0, 1280, 720))
	t.check(frost_board.theme() == "frost" and frost_board.scenery("ruins") == "ruins_frost" and frost_board.scenery("yard") == "yard_frost" and frost_board.scenery("hq") == "hq" and frost_board.scenery("factory") == "factory", "on a frost map the board draws snowed-in wrecks and scrapyards (buildings stay)")
	var frost_ruin := Art.structure(frost_board.scenery("ruins"), frost_board.rotation_steps, absi(2 * 7 + 1 * 13))
	t.check(not frost_ruin.is_empty() and (frost_ruin.texture as Texture2D).resource_path.get_file().begins_with("ruins_frost_"), "a ruin on a frost map is drawn with a frost sprite")
	var marrow_unit: Dictionary = frost_battle.units[1]
	t.check(frost_board.unit_sprite(marrow_unit).texture == Art.unit("commander_marrow", 1, posmod(frost_board.facing_of(marrow_unit) + frost_board.rotation_steps, 4)).texture, "the board draws Marrow with her own model")
	var marrow_head := frost_board.unit_point(marrow_unit) + Vector2(0, -frost_board.unit_height(marrow_unit) + 2.0)
	t.check(frost_board.cell_at(marrow_head) == marrow_unit.cell and frost_board.unit_height(marrow_unit) < frost_board.half * 2.2, "a click on the top of Marrow's hood picks her, and her click box stays near her tile")
	# Snow falls on the frost map (a few dozen flakes), and not with calm effects.
	var settings: Node = t.get_tree().root.get_node("Settings")
	var was_calm: bool = settings.calm
	settings.calm = false
	for i in 3:
		await t.get_tree().process_frame
	t.check(frost_board.snowing() and frost_board._snowed and frost_board._flakes.size() >= 8 and frost_board._flakes.size() <= 120, "light snow falls on a frost map (%d flakes)" % frost_board._flakes.size())
	settings.calm = true
	for i in 2:
		await t.get_tree().process_frame
	t.check(not frost_board.snowing() and not frost_board._snowed, "and none with calm effects")
	frost_board.turn_view(1)
	frost_board.set_zoom(2.5)
	await t.get_tree().process_frame
	t.check(frost_board.scenery("ruins") == "ruins_frost", "the frost board still draws after a turn and a zoom")
	settings.calm = was_calm
	frost_board.queue_free()

	# A battle's sounds.
	var audio: Node = t.get_tree().root.get_node("Audio")
	var main: Node = load("res://main.tscn").instantiate()
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real_path: String = saves.path
	saves.path = "user://test_saves/art_battle.json"
	saves.forget_battle()
	t.add_child(main)
	await t.get_tree().process_frame
	main.show_game({}, false)
	var game = main.screen
	var scout := -1
	for i in game.battle.units.size():
		if int(game.battle.units[i].side) == 0 and game.battle.can_move(i):
			scout = i
			break
	game.click_cell(game.battle.units[scout].cell)
	t.check(audio.last_played == "select", "picking a unit chirps")
	game.end_turn_pressed()
	game.end_turn_pressed()
	t.check(audio.last_played == "enemy_turn", "the enemy's turn sounds its horn")
	game.finish_enemy_turn()
	t.check(audio.last_played == "your_turn", "and yours sounds the other")
	main.queue_free()
	await t.get_tree().process_frame
	saves.forget_battle()
	saves.path = real_path
	saves.load_saves()
