extends RefCounted
## data/*.json fits together: every level's tools exist, highways sit on the map edge,
## stars go up, stage arrays have four entries, and the rules have every number the
## code reads. A typo here would otherwise only show up mid-level.

const DB := preload("res://scripts/db.gd")

const RULES := ["hill_cost_factor", "hill_points_factor", "fix_points", "jam_points", "jam_radius", "power_radius", "park_radius", "bridge_cost", "growth_seconds", "shop_radius", "jobs_radius", "smog_radius", "worker_radius", "shop_customers", "factory_workers", "combo_window", "combo_step", "combo_max", "fire_points", "time_bonus_per_second"]


func run(t) -> void:
	var b := DB.buildings()
	for key in ["tools", "zones", "rules"]:
		t.check(b.get(key) is Dictionary, "buildings.json has %s" % key)
	for rule: String in RULES:
		t.check(b.rules.has(rule), "buildings.json rules has %s" % rule)
	for zone: String in ["home", "shop", "factory"]:
		t.check(b.tools.has(zone) and b.zones.has(zone), "%s is both a tool and a zone" % zone)
		for field: String in ["population", "income", "points"]:
			t.check(b.zones[zone].get(field) is Array and b.zones[zone][field].size() == 4, "%s.%s has one value per stage (4)" % [zone, field])
	for tool_id: String in b.tools:
		var tool: Dictionary = b.tools[tool_id]
		t.check(tool.get("name", "") != "" and tool.get("hint", "") != "" and tool.has("cost") and tool.get("kind", "") in ["road", "zone", "structure", "bulldoze"], "tool %s has a name, a hint, a cost and a kind" % tool_id)

	# The endless mode's map maker: same seed, same map; highways on land at the edges.
	const Mapgen := preload("res://scripts/city/mapgen.gd")
	var e := DB.endless()
	t.check(float(e.get("milestone", 0)) > 0.0 and float(e.get("extra_time", 0)) > 0.0, "endless milestones and bonus time are positive")
	for key in ["name", "blurb", "unlock_after", "time", "coins", "tools", "milestone", "extra_time", "escalate_seconds", "min_gap_factor", "fires", "blackouts", "jams"]:
		t.check(e.has(key), "endless has %s" % key)
	for seed_value in [1, 2, 3, 99, 12345]:
		var first_map := Mapgen.endless_level(seed_value, e)
		var second_map := Mapgen.endless_level(seed_value, e)
		t.check(first_map.terrain == second_map.terrain and first_map.entries == second_map.entries, "seed %d makes the same map twice" % seed_value)
		var river := 0
		for row: String in first_map.terrain:
			river += row.count("~")
		t.check(river >= 32, "seed %d has a river across the map" % seed_value)
		for entry: Array in first_map.entries:
			t.check(first_map.terrain[int(entry[1])][int(entry[0])] == "." and (int(entry[0]) == 0 or int(entry[0]) == 15), "seed %d: highway %s is on land at an edge" % [seed_value, entry])
	t.check(Mapgen.endless_level(1, e).terrain != Mapgen.endless_level(2, e).terrain, "different seeds make different maps")

	var ids := {}
	var levels := DB.levels()
	t.check(levels.size() >= 3, "there are at least three levels")
	for level: Dictionary in levels:
		var id: String = level.get("id", "")
		t.check(id != "" and not ids.has(id), "level id %s is set and unique" % id)
		ids[id] = true
		for field in ["name", "blurb", "size", "entries", "time", "target", "coins", "tools", "stars"]:
			t.check(level.has(field), "%s has %s" % [id, field])
		var w := int(level.size[0])
		var h := int(level.size[1])
		for entry: Array in level.entries:
			var x := int(entry[0])
			var y := int(entry[1])
			var on_edge := (x == 0 or y == 0 or x == w - 1 or y == h - 1) and x >= 0 and y >= 0 and x < w and y < h
			t.check(on_edge, "%s: highway %s is on the map edge" % [id, entry])
		for tool_id: String in level.tools:
			t.check(b.tools.has(tool_id), "%s: tool %s exists" % [id, tool_id])
		t.check(level.tools.has("road") and level.tools.has("home") and level.tools.has("bulldoze"), "%s has roads, homes and bulldoze" % id)
		t.check(int(level.stars[0]) < int(level.stars[1]), "%s: three stars need more than two" % id)
		if level.has("terrain"):
			var rows: Array = level.terrain
			t.check(rows.size() == h, "%s: terrain has one row per tile row" % id)
			for row: String in rows:
				t.check(row.length() == w and row.replace(".", "").replace("~", "").replace("=", "").replace("^", "") == "", "%s: terrain rows are %d of . ~ = ^" % [id, w])
			for entry: Array in level.entries:
				var ch: String = rows[int(entry[1])][int(entry[0])]
				t.check(ch == "." or ch == "=", "%s: highway %s isn't on open water" % [id, entry])
		if level.get("power", false):
			t.check(level.tools.has("power"), "%s: a power level has the power tool" % id)
			t.check(float(level.get("grant", 0)) > 0.0, "%s: a power level has a grant (no soft-lock)" % id)
		if level.get("fires") != null:
			t.check(level.fires.has("first") and level.fires.has("every") and level.fires.has("burn"), "%s: fires has first, every and burn" % id)
