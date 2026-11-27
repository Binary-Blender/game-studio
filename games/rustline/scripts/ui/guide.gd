extends Control
## The Field guide: what the player needs to know, any time. Opened from the title (as
## its own page, over a dimmed Outpost) and from the pause card (over the paused battle,
## which stays paused and unchanged; closing it returns to the pause card). A list of
## pages on the left: How to win, Units, Terrain, Buildings, Commanders; the page on the
## right scrolls with the wheel. Back (or Esc) closes it.
##
## Everything comes from data/rules.json and data/campaign.json, so it stays right when
## the numbers change: each unit's "strong against" and "weak against" are worked out
## from the damage table (strong_against(), weak_against()), the terrain table from
## rules.terrain, incomes from rules.income, who joins when from the campaign's unlocks.

## Back or Esc: the owner closes the guide (main returns to the title; the battle frees
## it and shows its pause card again).
signal closed

const Battle := preload("res://scripts/rules/battle.gd")
const Board := preload("res://scripts/board.gd")
const Art := preload("res://scripts/art.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")
const SaveFiles := preload("res://autoload/saves.gd")

## [id, what the list shows].
const TABS := [["win", "How to win"], ["units", "Units"], ["terrain", "Terrain"], ["buildings", "Buildings"], ["commanders", "Commanders"]]
const CLASSES := ["foot", "wheels", "treads", "air"]
const CLASS_NAMES := {"foot": "Foot", "wheels": "Wheels", "treads": "Treads", "air": "Air"}
## How many targets and attackers a unit's strong and weak lines name.
const LIST_SIZE := 3
## A hit this hard (of 10) or harder counts as strong; a unit whose best hits are lighter
## isn't built to fight.
const STRONG_MIN := 4.0
## What a kind of building is for (its numbers come from the rules).
const BUILDING_ROLES := {
	"hq": "Each side's base, marked with a gold star. Capture the enemy's headquarters to win; lose yours and you lose.",
	"factory": "On your turn, click a factory you own and pick a unit to build there with scrap; it can move from your next turn. Capture the enemy's to build there yourself.",
	"yard": "Salvage: it builds nothing, but every yard you hold means more scrap for more machines.",
}

## The page showing.
var tab := "win"
## The map theme the terrain swatches are drawn in (the battle's, or the frontier's).
var palette := "rust"
## True on the title's route: the guide is a page of its own, over a dimmed map. False
## over a battle: a veil over the paused board.
var standalone := true
## Tab id -> its button.
var tab_buttons := {}
var close_button: Button
var scroll: ScrollContainer
var content: VBoxContainer
var _board: Board


func _ready() -> void:
	theme = Style.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_fit)
	mouse_filter = MOUSE_FILTER_STOP   # nothing behind it takes a click
	if standalone:
		var table := ColorRect.new()
		table.color = Style.TABLE
		table.set_anchors_preset(PRESET_FULL_RECT)
		table.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(table)
		var backdrop := Battle.new()
		backdrop.setup(DB.map("outpost"), DB.rules())
		_board = Board.new()
		_board.battle = backdrop
		_board.interactive = false
		_board.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_board)
		_fit()
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.04, 0.05, 0.78 if standalone else 0.94)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	page.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_child(page)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	header.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	titles.mouse_filter = MOUSE_FILTER_IGNORE
	header.add_child(titles)
	titles.add_child(Style.label("Field guide", 40, Style.ACCENT, true))
	titles.add_child(Style.label("How to win, and what every machine, ground and building does.", 20, Style.MUTED))
	close_button = Style.button("Back" if standalone else "Close", Vector2(200, 56))
	close_button.tooltip_text = ("Back to the title" if standalone else "Back to the paused battle") + " (Esc)"
	close_button.set_meta("shortcut", "back")
	close_button.size_flags_vertical = SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(body)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tabs.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(tabs)
	for entry: Array in TABS:
		var b := Style.button(entry[1], Vector2(240, 60), 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(show_tab.bind(entry[0]))
		tabs.add_child(b)
		tab_buttons[entry[0]] = b
	var panel := Style.panel(Color(Style.PANEL, 0.96), 14, 24)
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.mouse_filter = MOUSE_FILTER_PASS
	body.add_child(panel)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(content)
	show_tab(tab)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("back"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()


func _fit() -> void:
	if _board != null:
		_board.fit(Rect2(Vector2.ZERO, get_viewport_rect().size))


## Shows page `id` (one of TABS), scrolled to its top.
func show_tab(id: String) -> void:
	if not tab_buttons.has(id):
		id = "win"
	tab = id
	for key: String in tab_buttons:
		var b: Button = tab_buttons[key]
		if key == id:
			b.add_theme_stylebox_override("normal", Style.box(Style.PANEL_LIGHT, 10, Style.ACCENT, 3, 12))
			b.add_theme_stylebox_override("hover", Style.box(Style.PANEL_LIGHT.lightened(0.15), 10, Style.ACCENT, 3, 12))
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	match id:
		"win": _win_page()
		"units": _units_page()
		"terrain": _terrain_page()
		"buildings": _buildings_page()
		"commanders": _commanders_page()
	scroll.scroll_vertical = 0


# --- the pages ----------------------------------------------------------------------------

func _win_page() -> void:
	var rules := DB.rules()
	_heading("Win and lose")
	_text("Win by any one of these:")
	_bullets(["Destroy the enemy commander", "Capture their headquarters", "Destroy every enemy machine"])
	_text("You lose if your commander falls, your headquarters is taken, or your army is gone. Commanders and headquarters carry a gold star.", Style.MUTED)
	_heading("Turns")
	_text("On your turn each of your units moves and acts once, in any order. Click a unit: the tiles it can reach light blue and what it can attack lights red. Click a blue tile to move, then attack, Capture or Wait. Press End turn (Space) when you're done, and the enemy plays by the same rules. A round is both turns.")
	_heading("Scrap and income")
	_text("You start with %d scrap. At the start of each of your turns, every building you hold pays: %s." % [_starting_scrap(rules), _income_text(rules)])
	_heading("Capturing")
	_text("%s can capture. Stand on an enemy or unowned building and press Capture: a building has %d capture points, and each Capture takes off as many as the unit's hit points, so a full-health unit needs two turns. Moving off or being destroyed starts it over. See Buildings." % [_join(_names(_capturers(rules))), int(rules.capture_points)])
	_heading("Building")
	_text("Click a factory you own on your turn and pick a unit; its cost comes out of your scrap, and it can move from your next turn. Early campaign missions build only some kinds. Prices are on the Units page.")
	_heading("The forecast")
	_text("With a unit picked, hover an enemy: the forecast shows exactly what will happen, the damage you deal and the counter-attack you take. There are no dice. Damage is the attacker's number (Units page) × its health out of %d × (1 − the defender's cover), so a unit at half health hits half as hard. A defender that survives and can reach the attacker hits back. Ranged units never counter and can't be countered, and they can't move and fire in the same turn." % int(rules.hp))
	_heading("Undo")
	_text("Moved to the wrong tile? Undo (Z) takes the move back, as long as the unit hasn't acted yet. Attacks, captures and builds can't be undone. Right-click (or Esc) lets go of a picked unit.")
	_heading("Abilities and the meter")
	_text("Each commander has one ability. The meter in the top bar fills as your side deals and takes damage; when it's full, press the ability's button to use it, and the meter starts again. The enemy commander has one too. See Commanders.")
	_heading("Ranks")
	_text("In the campaign a commander gains a rank after every two missions first won with them, up to rank %d. Each rank makes the ability stronger, and it needs 15%% less charge." % SaveFiles.MAX_RANK)
	_heading("Grades")
	_text("A won mission is graded. S: won within its par rounds, losing no more than its par units (both on the campaign screen). A: within par + %d rounds. B: any other win. Replay a won mission any time for a better grade. Skirmishes score points instead: win in fewer rounds, losing fewer machines." % grade_margin())


func _units_page() -> void:
	var rules := DB.rules()
	_text("Strong and weak numbers are hit points a full-health attacker takes off a %d-hp target before cover." % int(rules.hp), Style.MUTED)
	for u: Dictionary in rules.units:
		content.add_child(_unit_card(rules, u))


func _unit_card(rules: Dictionary, u: Dictionary) -> Control:
	var id := str(u.id)
	var card := _card()
	var row := _row(16)
	card.add_child(row)
	row.add_child(_picture(Art.unit_icon(id, 0), 88))
	var words := _column(4)
	row.add_child(words)
	var name_row := _row(14)
	words.add_child(name_row)
	name_row.add_child(Style.label(str(u.name), 26, Style.TEAM[0], true))
	var cost := Style.label("%d scrap" % int(u.cost) if int(u.cost) > 0 else "Leads the army; not built", 20, Style.GOLD)
	cost.size_flags_vertical = SIZE_SHRINK_CENTER
	name_row.add_child(cost)
	var stats := ["Move %d" % int(u.move), CLASS_NAMES.get(str(u["class"]), str(u["class"]).capitalize())]
	if can_attack(rules, id):
		stats.append("range " + _range_text(u.range))
	if bool(u.get("ranged", false)):
		stats.append("can't move and fire")
	stats.append("captures" if bool(u.get("captures", false)) else "can't capture")
	if str(u["class"]) == "air":
		stats.append("flies")
	if int(u.get("heals", 0)) > 0:
		stats.append("mends %d hp" % int(u.heals))
	words.add_child(_wrap("  ·  ".join(stats), 18, Style.MUTED))
	words.add_child(_wrap(str(u.get("about", "")), 18, Style.TEXT))
	for line: Array in unit_lines(rules, id):
		words.add_child(_wrap(line[0], 18, line[1]))
	return card


## A unit's counter lines, worked out from the damage table: [[text, colour]].
static func unit_lines(rules: Dictionary, id: String) -> Array:
	var out := []
	var strong := strong_against(rules, id)
	if not strong.is_empty():
		out.append(["Strong against: " + _amounts(rules, strong), Style.GOOD])
	elif can_attack(rules, id):
		out.append(["Not built to fight: its hits are light.", Style.MUTED])
	else:
		out.append(["Can't attack.", Style.MUTED])
	var weak := weak_against(rules, id)
	if not weak.is_empty():
		out.append(["Weak against: " + _amounts(rules, weak), Style.BAD])
	if can_attack(rules, id):
		var misses := cant_hit(rules, id)
		if not misses.is_empty():
			out.append(["Can't hit: " + _join(_names(misses)) + ".", Style.MUTED])
	var safe := safe_from(rules, id)
	var hitters := hit_by(rules, id)
	if not safe.is_empty():
		if safe.size() > hitters.size():
			out.append(["Only %s can hit it." % _join(_names(hitters)), Style.MUTED])
		else:
			out.append(["Can't be hit by: %s." % _join(_names(safe)), Style.MUTED])
	return out


func _terrain_page() -> void:
	var rules := DB.rules()
	_text("Cover is the share of damage a unit standing there stops. Move costs are move points a step; a dash can't enter.", Style.MUTED)
	var grid := GridContainer.new()
	grid.columns = 3 + CLASSES.size()
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 6)
	grid.mouse_filter = MOUSE_FILTER_PASS
	content.add_child(grid)
	for heading: String in ["", "Ground", "Cover"] + CLASSES.map(func(c: String) -> String: return CLASS_NAMES[c]):
		grid.add_child(Style.label(heading, 18, Style.GOLD, true))
	for ch: String in rules.terrain:
		var t: Dictionary = rules.terrain[ch]
		grid.add_child(swatch(ch, 64.0))
		for cell: Label in [Style.label(str(t.name), 20, Style.TEXT, true), Style.label(_percent(float(t.defence)), 20)]:
			cell.size_flags_vertical = SIZE_SHRINK_CENTER
			grid.add_child(cell)
		for c: String in CLASSES:
			var cost := int(t.cost.get(c, 0))
			var l := Style.label(str(cost) if cost > 0 else "—", 20, Style.TEXT if cost > 0 else Style.MUTED)
			l.size_flags_vertical = SIZE_SHRINK_CENTER
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(l)
	_heading("Who moves how")
	for c: String in CLASSES:
		var members := []
		for u: Dictionary in rules.units:
			if str(u["class"]) == c:
				members.append(str(u.id))
		if not members.is_empty():
			_text("%s: %s" % [CLASS_NAMES[c], _join(_names(members))])
	_heading("Height")
	_text("Ground stands at heights 0 to 3. Climbing one level costs one more move point; a step of two levels or more is a cliff, and ground units can't climb it.")
	_text("A unit standing higher than its attacker gets %s more cover a level (up to two levels). Cover never goes above %s." % [_percent(float(rules.height_defence)), _percent(float(rules.max_defence))])
	_text("A ranged unit standing higher than its target reaches one tile further.")
	_text("Flyers cross any tile and ignore height and cliffs, but get no cover from ground or height.", Style.MUTED)


func _buildings_page() -> void:
	var rules := DB.rules()
	_text("Buildings nobody holds fly grey flags; yours fly teal square flags, the enemy's red pennants.", Style.MUTED)
	for ch: String in rules.terrain:
		var t: Dictionary = rules.terrain[ch]
		if not t.has("building"):
			continue
		var kind := str(t.building)
		var card := _card()
		var row := _row(18)
		card.add_child(row)
		var art := swatch(ch, 96.0)
		art.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(art)
		var words := _column(4)
		row.add_child(words)
		words.add_child(Style.label(str(t.name), 26, Style.TEAM[0], true))
		var numbers := "Pays %d scrap at the start of each of your turns  ·  %s cover" % [int(rules.income.get(kind, 0)), _percent(float(t.defence))]
		words.add_child(_wrap(numbers, 18, Style.GOLD))
		if BUILDING_ROLES.has(kind):
			words.add_child(_wrap(BUILDING_ROLES[kind], 18, Style.TEXT))
		content.add_child(card)
	_heading("Capturing")
	_text("%s can capture. Stand on an enemy or unowned building and press Capture. A building has %d capture points; each Capture takes off as many as the unit's hit points (a full-health unit: two turns). If the unit moves off or is destroyed, the count starts over." % [_join(_names(_capturers(rules))), int(rules.capture_points)])
	_text("A captured building is yours: it pays you from your next turn, a factory builds for you, and it stops paying the enemy. Capture the enemy's headquarters and you win.")


func _commanders_page() -> void:
	var rules := DB.rules()
	_text("A commander is a unit on the board: tough, able to capture, and if it falls the battle is lost. Its meter fills as its side deals and takes damage; a full meter lets it use its ability once.", Style.MUTED)
	var joins := join_acts()
	var leads := enemy_acts()
	var saves := get_tree().root.get_node_or_null("Saves")
	_heading("Your commanders")
	for id: String in rules.commanders:
		if joins.has(id):
			var note := "Joins in act %d" % int(joins[id])
			if int(joins[id]) == 0 or (saves != null and saves.is_unlocked(id)):
				note = "Rank %d" % (saves.rank(id) if saves != null else 1)
			content.add_child(_commander_card(id, 0, note))
	_heading("Enemy warlords")
	for id: String in rules.commanders:
		if not joins.has(id):
			var note := ""
			if leads.has(id):
				note = "Act %d's warlord" % int(leads[id])
			if id in DB.SKIRMISH_ENEMIES:
				note += ("  ·  " if note != "" else "") + "a skirmish foe"
			content.add_child(_commander_card(id, 1, note))


func _commander_card(id: String, side: int, note: String) -> Control:
	var c := DB.commander(id)
	var card := _card()
	var row := _row(16)
	card.add_child(row)
	var icon := Art.unit_icon("commander_" + id, side)
	row.add_child(_picture(icon if icon != null else Art.unit_icon("commander", side), 88))
	var words := _column(2)
	row.add_child(words)
	var name_row := _row(14)
	words.add_child(name_row)
	name_row.add_child(Style.label(str(c.get("name", id)), 26, Style.TEAM[side], true))
	if note != "":
		var tag := Style.label(note, 18, Style.GOLD)
		tag.size_flags_vertical = SIZE_SHRINK_CENTER
		name_row.add_child(tag)
	words.add_child(Style.label(str(c.get("ability_name", "")), 22, Style.GOLD, true))
	words.add_child(_wrap(str(c.get("about", "")), 18, Style.TEXT))
	var base := int(c.get("charge", 0))
	words.add_child(_wrap("Meter: %d points (%d at rank 2, %d at rank 3)" % [charge(base, 1), charge(base, 2), charge(base, 3)], 18, Style.MUTED))
	return card


# --- worked out from the data -------------------------------------------------------------

## The unit ids in the rules' order.
static func types(rules: Dictionary) -> Array:
	return rules.units.map(func(u: Dictionary) -> String: return str(u.id))


static func can_attack(rules: Dictionary, id: String) -> bool:
	for t: String in types(rules):
		if float(rules.damage[id].get(t, 0.0)) > 0.0:
			return true
	return false


## The (up to LIST_SIZE) other units `id` hits hardest, at least STRONG_MIN, hardest
## first: [[type, damage]]. Commanders aren't counted (nobody builds one).
static func strong_against(rules: Dictionary, id: String) -> Array:
	var out := []
	for t: String in types(rules):
		if t != id and t != "commander" and float(rules.damage[id][t]) >= STRONG_MIN:
			out.append([t, float(rules.damage[id][t])])
	return _top(rules, out)


## The (up to LIST_SIZE) other units that hit `id` hardest, hardest first.
static func weak_against(rules: Dictionary, id: String) -> Array:
	var out := []
	for a: String in types(rules):
		if a != id and a != "commander" and float(rules.damage[a][id]) > 0.0:
			out.append([a, float(rules.damage[a][id])])
	return _top(rules, out)


## The units `id` can't attack at all.
static func cant_hit(rules: Dictionary, id: String) -> Array:
	return types(rules).filter(func(t: String) -> bool: return float(rules.damage[id][t]) <= 0.0)


## The units that can attack something but not `id`.
static func safe_from(rules: Dictionary, id: String) -> Array:
	return types(rules).filter(func(a: String) -> bool: return can_attack(rules, a) and float(rules.damage[a][id]) <= 0.0)


## Every unit that can attack `id` (itself and commanders included).
static func hit_by(rules: Dictionary, id: String) -> Array:
	return types(rules).filter(func(a: String) -> bool: return float(rules.damage[a][id]) > 0.0)


## Hardest first; a tie keeps the rules' order.
static func _top(rules: Dictionary, pairs: Array) -> Array:
	var order := types(rules)
	pairs.sort_custom(func(a: Array, b: Array) -> bool:
		return a[1] > b[1] or (a[1] == b[1] and order.find(a[0]) < order.find(b[0])))
	return pairs.slice(0, LIST_SIZE)


## A commander's meter at `rank` (as Battle.charge_needed works it out).
static func charge(base: int, rank: int) -> int:
	return maxi(1, roundi(float(base) * (1.0 - 0.15 * float(rank - 1))))


## How many rounds past par still earn an A (asked of the saves' grade(), so it can't drift).
static func grade_margin() -> int:
	var probe := {"par": {"rounds": 10, "lost": 0}}
	var k := 0
	while k < 50 and SaveFiles.grade(probe, 11 + k, 99) == "A":
		k += 1
	return k


## The player's commanders -> the act they join in (0 for those who start).
static func join_acts() -> Dictionary:
	var out := {}
	for id: Variant in DB.campaign().start_commanders:
		out[str(id)] = 0
	for entry: Dictionary in DB.missions():
		for id: Variant in entry.mission.get("unlocks", []):
			if not out.has(str(id)):
				out[str(id)] = int(entry.act) + 1
	return out


## The enemy commanders -> the first act whose missions they lead.
static func enemy_acts() -> Dictionary:
	var out := {}
	for entry: Dictionary in DB.missions():
		var map := DB.map(str(entry.mission.get("map", "")))
		var leaders: Array = map.get("commanders", [])
		if leaders.size() > 1 and not out.has(str(leaders[1])):
			out[str(leaders[1])] = int(entry.act) + 1
	return out


static func _capturers(rules: Dictionary) -> Array:
	return types(rules).filter(func(t: String) -> bool: return bool(rules.units[types(rules).find(t)].get("captures", false)))


static func _starting_scrap(rules: Dictionary) -> int:
	var s: Variant = rules.starting_scrap
	return int(s[0]) if s is Array else int(s)


## "10 for a headquarters, 10 for a factory..." or "10 scrap each" when they're all the same.
static func _income_text(rules: Dictionary) -> String:
	var parts := []
	var amounts := {}
	for ch: String in rules.terrain:
		var t: Dictionary = rules.terrain[ch]
		if t.has("building"):
			var n := int(rules.income.get(str(t.building), 0))
			amounts[n] = true
			parts.append("%d for a %s" % [n, str(t.name).to_lower()])
	if amounts.size() == 1:
		return "%d scrap each (headquarters, factories and salvage yards alike)" % int(amounts.keys()[0])
	return _join(parts)


static func _name_of(rules: Dictionary, id: String) -> String:
	for u: Dictionary in rules.units:
		if str(u.id) == id:
			return str(u.name)
	return id.capitalize()


static func _names(ids: Array) -> Array:
	var rules := DB.rules()
	return ids.map(func(id: String) -> String: return _name_of(rules, id))


## "Artillery 9, Lancer 8.5 and Mender 8.5".
static func _amounts(rules: Dictionary, pairs: Array) -> String:
	return _join(pairs.map(func(p: Array) -> String: return "%s %s" % [_name_of(rules, p[0]), _number(p[1])]))


static func _number(f: float) -> String:
	return str(roundi(f)) if is_equal_approx(f, roundf(f)) else "%.1f" % f


static func _percent(f: float) -> String:
	return "%d%%" % roundi(f * 100.0)


static func _range_text(r: Array) -> String:
	return str(int(r[0])) if int(r[0]) == int(r[1]) else "%d-%d" % [int(r[0]), int(r[1])]


## "A", "A and B", "A, B and C".
static func _join(items: Array) -> String:
	if items.size() <= 1:
		return "".join(items)
	return ", ".join(items.slice(0, items.size() - 1)) + " and " + str(items[-1])


# --- building blocks ----------------------------------------------------------------------

## A small isometric block of terrain `ch` in the current palette, with its structure
## (building or ruins) on it when there's art.
func swatch(ch: String, w: float) -> Control:
	var pal := Style.theme_colours(palette)
	var t: Dictionary = DB.rules().terrain.get(ch, {})
	var key := "ground"
	match ch:
		"=": key = "road"
		":": key = "rubble"
		"#": key = "ruins"
		"~": key = "water"
		"b": key = "bridge"
	var top: Color = pal[key]
	var kind := str(t.get("building", "ruins" if ch == "#" else ""))
	var sprite := {}
	if kind != "":
		var themed := kind + "_" + palette
		sprite = Art.structure(themed if kind != "hq" and kind != "factory" and Art.has_structure(themed) else kind, 0)
	var hw := w * 0.45
	var hh := hw * 0.5
	var depth := hh * 0.8
	var scale_k := hw / float(sprite.get("half_tile_px", 128.0))
	var centre_y := hh + 2.0
	if not sprite.is_empty():
		centre_y = maxf(centre_y, float(sprite.top) * scale_k + 2.0)
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, centre_y + hh + depth + 2.0)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var o := Vector2(w * 0.5, centre_y)
		var n := o + Vector2(0, -hh)
		var e := o + Vector2(hw, 0)
		var s := o + Vector2(0, hh)
		var west := o + Vector2(-hw, 0)
		var d := Vector2(0, depth)
		c.draw_colored_polygon(PackedVector2Array([west, s, s + d, west + d]), top.darkened(0.3))
		c.draw_colored_polygon(PackedVector2Array([s, e, e + d, s + d]), top.darkened(0.45))
		c.draw_colored_polygon(PackedVector2Array([n, e, s, west]), top)
		if ch == "=" or ch == "b":
			var stripe: Color = pal["water"] if ch == "b" else Color(1, 1, 1, 0.25)
			if ch == "b":
				# The bridge's deck over water: water at the two open corners.
				c.draw_colored_polygon(PackedVector2Array([n, n.lerp(e, 0.3), west.lerp(n, 0.7)]), stripe)
				c.draw_colored_polygon(PackedVector2Array([s, s.lerp(west, 0.3), e.lerp(s, 0.7)]), stripe)
			else:
				c.draw_line(west.lerp(n, 0.5), s.lerp(e, 0.5), stripe, 2.0)
		c.draw_polyline(PackedVector2Array([n, e, s, west, n]), pal["edge"], 1.0)
		if not sprite.is_empty():
			var tex: Texture2D = sprite.texture
			var anchor: Vector2 = sprite.anchor
			c.draw_texture_rect(tex, Rect2(o - anchor * scale_k, tex.get_size() * scale_k), false))
	return c


func _heading(text: String) -> void:
	var l := Style.label(text, 24, Style.GOLD, true)
	if content.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 4)
		gap.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(gap)
	content.add_child(l)


func _text(text: String, colour := Style.TEXT) -> void:
	content.add_child(_wrap(text, 19, colour))


func _bullets(lines: Array) -> void:
	for line: String in lines:
		content.add_child(_wrap("   •  " + line, 19, Style.TEXT))


static func _wrap(text: String, size: int, colour: Color) -> Label:
	var l := Style.label(text, size, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(240, 0)
	return l


static func _card() -> PanelContainer:
	var card := Style.panel(Style.PANEL_LIGHT, 12, 14)
	card.mouse_filter = MOUSE_FILTER_PASS   # the wheel still scrolls the page over a card
	return card


static func _row(gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = MOUSE_FILTER_PASS
	return row


static func _column(gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.mouse_filter = MOUSE_FILTER_PASS
	return column


static func _picture(texture: Texture2D, side: float) -> Control:
	var frame := Style.panel(Style.PANEL_DARK, 12, 6)
	frame.size_flags_vertical = SIZE_SHRINK_BEGIN
	frame.mouse_filter = MOUSE_FILTER_PASS
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(side, side)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = texture
	picture.mouse_filter = MOUSE_FILTER_PASS
	frame.add_child(picture)
	return frame
