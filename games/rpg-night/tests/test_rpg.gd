extends RefCounted
## Unit tests for RPG Night's catalog and shared turn-based roguelike engine across all 3 GM modules.

const RpgCatalog := preload("res://scripts/catalog.gd")
const RpgEngine := preload("res://scripts/engine.gd")


func run(t) -> void:
	var mods := RpgCatalog.all_modules()
	t.check(mods.size() == 3, "catalog contains 3 launch RPG modules")

	for mod in mods:
		var mid := str(mod["id"])
		var gm := RpgCatalog.get_npc(str(mod["gm_id"]))
		t.check(str(gm.get("name", "")) != "", "%s GM resolves in catalog" % mid)
		t.check((mod["classes"] as Array).size() == 3, "%s has 3 playable classes" % mid)
		t.check((mod["party"] as Array).size() == 2, "%s has 2 AI party companions" % mid)

		for cls_i in range(3):
			var st: Dictionary = RpgEngine.new_run(mid, cls_i, 1000 + cls_i)
			t.check(int(st["floor"]) == 1, "%s cls %d starts on floor 1" % [mid, cls_i])
			t.check(not bool(st["over"]), "%s cls %d starts alive" % [mid, cls_i])
			t.check((st["tiles"] as Array).size() == RpgEngine.MAP_W * RpgEngine.MAP_H, "%s grid size matches MAP_W*MAP_H" % mid)
			t.check((st["allies"] as Array).size() == 2, "%s spawns 2 allies" % mid)
			var vis_seen := 0
			for v in (st["vis"] as Array):
				if int(v) == 2:
					vis_seen += 1
			t.check(vis_seen > 0, "%s computes initial FOV visibility" % mid)

		# Verify deterministic turn execution & search action
		var s1: Dictionary = RpgEngine.new_run(mid, 0, 4242)
		var s2: Dictionary = RpgEngine.new_run(mid, 0, 4242)
		t.check(int(s1["hero"]["x"]) == int(s2["hero"]["x"]) and int(s1["hero"]["y"]) == int(s2["hero"]["y"]), "%s deterministic seed places hero identically" % mid)
		var after: Dictionary = RpgEngine.act(s1, {"kind": "search"})
		t.check(int(after["turn"]) == 1, "%s search advances turn counter" % mid)
