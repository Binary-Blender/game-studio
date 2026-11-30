extends RefCounted
## The story data holds together, and the walkthrough: the whole of the 0.1 slice played
## from the gate to the end through the same actions the clicks make, reclaiming both
## memories, with drift and saving checked on the way.

const World := preload("res://scripts/story/world.gd")


func run(t) -> void:
	var story := World.load_story()
	t.check(not story.is_empty(), "data/story.json parses")
	_check_data(t, story)
	_walkthrough(t, story)
	_drift(t, story)
	_saves(t, story)


func _check_data(t, story: Dictionary) -> void:
	var w := World.new(story)
	var bad := []
	for rid: String in story.rooms:
		var r: Dictionary = story.rooms[rid]
		if not r.has("now"):
			bad.append("%s has no Now" % rid)
		for lay: String in World.LAYERS:
			if not r.has(lay):
				continue
			var L: Dictionary = r[lay]
			var where := "%s:%s" % [rid, lay]
			if not FileAccess.file_exists("res://art/scenes/%s.jpg" % L.get("image", "")):
				bad.append("%s picture %s" % [where, L.get("image", "")])
			for dir: String in L.get("exits", {}):
				var to := str(L.exits[dir])
				if not story.rooms.has(to) or not story.rooms[to].has(lay):
					bad.append("%s exit %s to %s (no such room in this moment)" % [where, dir, to])
			# Every link in the text points at something that can be there.
			var texts := []
			for seg in L.get("text", []):
				texts.append(seg if seg is String else str(seg.get("text", "")))
			for thing: Dictionary in L.get("things", {}).values():
				for key: String in thing:
					texts.append_array(_says(thing[key]))
			for text: String in texts:
				for target: String in _links(text):
					if target.begins_with(">"):
						var dir := target.substr(1)
						if not L.get("exits", {}).has(dir) and not L.get("blocked", {}).has(dir):
							bad.append("%s links exit %s it doesn't have" % [where, dir])
					elif not L.get("things", {}).has(target) and not story.items.has(target) and not story.people.has(target):
						bad.append("%s links unknown %s" % [where, target])
			# Every open exit is linked somewhere in the room's text (the compass has them too).
			var all := " ".join(texts)
			for dir: String in L.get("exits", {}):
				if all.find("|>%s]" % dir) < 0:
					bad.append("%s doesn't mention its exit %s" % [where, dir])
			# Effects name real notes and items; "use:x" names a real item.
			for thing: Dictionary in L.get("things", {}).values():
				for key: String in thing:
					if key.begins_with("use:") and not story.items.has(key.substr(4)):
						bad.append("%s %s uses unknown item" % [where, key])
					_check_effects(story, thing[key], where, bad)
			_check_effects(story, L.get("enter", []), where, bad)
	for item: Dictionary in story.items.values():
		for key: String in item:
			_check_effects(story, item[key], "item", bad)
		if item.get("memory", false) and not item.has("home"):
			bad.append("memory item %s has no home" % item.name)
	for verb: String in ["look", "take", "use", "drop", "talk"]:
		if not story.verbs.has(verb):
			bad.append("no label for verb " + verb)
	t.check(bad.is_empty(), "the story data holds together: %s" % "; ".join(bad))
	w.start()
	t.check(w.room == "gate" and w.layer == "now" and w.inventory == ["lamp", "nurse_letter"], "the story starts at the gate, in the Now, with the lamp and the letter")


func _says(rule) -> Array:
	if rule is String:
		return [rule]
	if rule is Dictionary:
		return [str(rule.get("say", ""))]
	if rule is Array:
		var out := []
		for r in rule:
			out.append_array(_says(r))
		return out
	return []


func _check_effects(story: Dictionary, rule, where: String, bad: Array) -> void:
	var rules: Array = rule if rule is Array else [rule]
	for r in rules:
		if not r is Dictionary:
			continue
		for e: String in r.get("do", []):
			var kind := e.get_slice(":", 0)
			var arg := e.get_slice(":", 1)
			if kind == "note" and not story.notes.has(arg):
				bad.append("%s notes unknown %s" % [where, arg])
			if kind in ["give", "lose"] and not story.items.has(arg):
				bad.append("%s %s unknown item %s" % [where, kind, arg])


func _links(text: String) -> Array:
	var out := []
	var re := RegEx.create_from_string("\\[[^\\]|]+\\|([^\\]]+)\\]")
	for m in re.search_all(text):
		out.append(m.get_string(1))
	return out


## Asserts an action is offered (as a click would) and does it; returns the text.
func _do(t, w, action: Dictionary) -> String:
	match str(action.do):
		"verb":
			t.check(str(action.verb) in w.verbs_for(str(action.id)), "%s is offered for %s at %s" % [action.verb, action.id, w.here()])
		"use":
			t.check("use" in w.verbs_for(str(action.item)), "%s can be used" % action.item)
			t.check(not w.find(str(action.id)).is_empty(), "%s is here to use on, at %s" % [action.id, w.here()])
		"go":
			t.check(str(action.dir) in w.directions(), "%s is a direction at %s" % [action.dir, w.here()])
		"shift":
			t.check(str(action.layer) in w.layers_known(), "%s is a known moment" % action.layer)
	return w.do_action(action)


func _walkthrough(t, story: Dictionary) -> void:
	var w := World.new(story)
	w.start()
	_do(t, w, {"do": "verb", "verb": "read", "id": "nurse_letter"})
	var text := _do(t, w, {"do": "go", "dir": "north"})
	t.check(w.room == "hall" and w.flags.has("met_quill") and text.contains("Quill"), "Quill meets you in the hall")
	t.check(w.do_action({"do": "go", "dir": "up"}).contains("drop") and w.room == "hall", "the stair is collapsed in the Now")
	t.check(w.layers_known() == ["now"], "before the clock, you know only Now")
	t.check(_do(t, w, {"do": "hint"}).contains("clock"), "Quill's first hint is the clock")
	_do(t, w, {"do": "verb", "verb": "touch", "id": "clock"})
	t.check("dive" in w.known and "dive" in w.notes, "touching the clock teaches diving")
	_do(t, w, {"do": "go", "dir": "north"})
	_do(t, w, {"do": "verb", "verb": "take", "id": "musicbox"})
	t.check(not w.inventory.has("musicbox"), "the moths guard the music box")
	_do(t, w, {"do": "use", "item": "lamp", "id": "moths"})
	_do(t, w, {"do": "verb", "verb": "take", "id": "musicbox"})
	t.check(w.inventory.has("musicbox"), "with the moths drawn to the lamp, the music box can be taken")
	_do(t, w, {"do": "shift", "layer": "then"})
	t.check(w.layer == "then" and w.image() == "conservatory_then", "diving shows the conservatory's evening")
	_do(t, w, {"do": "verb", "verb": "listen", "id": "radio"})
	t.check(w.flags.has("box_tuned"), "listening to the wireless with the music box teaches it the waltz")
	_do(t, w, {"do": "go", "dir": "south"})
	_do(t, w, {"do": "go", "dir": "west"})
	_do(t, w, {"do": "verb", "verb": "take", "id": "photo"})
	t.check(w.inventory.has("photo"), "the photograph comes off the birthday mantel")
	_do(t, w, {"do": "shift", "layer": "now"})
	_do(t, w, {"do": "use", "item": "photo", "id": "frame"})
	_do(t, w, {"do": "use", "item": "musicbox", "id": "piano"})
	t.check(w.reclaimed == ["photo", "song"], "both memories are reclaimed in the parlour")
	_do(t, w, {"do": "go", "dir": "east"})
	_do(t, w, {"do": "shift", "layer": "then"})
	_do(t, w, {"do": "go", "dir": "up"})
	t.check(w.room == "landing", "in Then the stair goes up to the landing")
	t.check(w.do_action({"do": "go", "dir": "east"}).contains("locked") and w.room == "landing", "the study is locked in Then")
	_do(t, w, {"do": "go", "dir": "west"})
	_do(t, w, {"do": "verb", "verb": "read", "id": "ledger"})
	t.check("ledger" in w.notes, "the ledger's inventory goes in the journal")
	# The map: back down to the hall in one click, still in Then.
	t.check(w.do_action({"do": "travel", "room": "kitchen"}).contains("haven’t been"), "the map only goes where you've been")
	_do(t, w, {"do": "travel", "room": "hall"})
	t.check(w.room == "hall" and w.layer == "then", "the map walks you to the hall through the afternoon")
	_do(t, w, {"do": "go", "dir": "east"})
	_do(t, w, {"do": "verb", "verb": "talk", "id": "ottilie"})
	_do(t, w, {"do": "verb", "verb": "take", "id": "key"})
	t.check(w.inventory.has("key"), "the study key comes off its hook")
	_do(t, w, {"do": "travel", "room": "landing"})
	_do(t, w, {"do": "shift", "layer": "now"})
	t.check(w.layer == "now" and w.inventory.has("key"), "memory-things come up into the Now with you")
	_do(t, w, {"do": "go", "dir": "east"})
	t.check(w.room == "study", "in the Now the fallen study door lets you in")
	t.check(w.do_action({"do": "shift", "layer": "then"}).contains("won’t take you") and w.layer == "now", "the study has no Then to dive into")
	_do(t, w, {"do": "use", "item": "key", "id": "desk"})
	t.check(w.flags.has("drawer_open") and not w.inventory.has("key"), "the key opens the drawer and stays in it")
	t.check(_do(t, w, {"do": "hint"}).contains("Read it"), "Quill's last hint is the letter")
	_do(t, w, {"do": "verb", "verb": "read", "id": "letter"})
	t.check(w.ended == "act1", "reading the letter ends the first part")
	t.check(w.do_action({"do": "look"}) == "", "nothing more happens after the end")
	t.check(w.drift < w.drift_max(), "the walkthrough never drifted out")


func _drift(t, story: Dictionary) -> void:
	var w := World.new(story)
	w.start()
	w.known.append("dive")
	w.do_action({"do": "go", "dir": "north"})
	w.do_action({"do": "go", "dir": "east"})
	w.do_action({"do": "shift", "layer": "then"})
	w.do_action({"do": "verb", "verb": "take", "id": "key"})
	t.check(w.inventory.has("key") and w.drift == 2, "each turn in Then adds a drift")
	var guard := 0
	while w.layer == "then" and guard < 50:
		w.do_action({"do": "verb", "verb": "look", "id": "range"})
		guard += 1
	t.check(w.layer == "now" and w.drift == 0, "at the drift limit you're pulled back to Now")
	t.check(not w.inventory.has("key") and w.places.key == "kitchen:then", "the key slips back to its hook")
	t.check(w.inventory.has("lamp"), "your own things stay with you")
	w.do_action({"do": "shift", "layer": "then"})
	for i in 4:
		w.do_action({"do": "verb", "verb": "look", "id": "range"})
	w.do_action({"do": "shift", "layer": "now"})
	var before: int = w.drift
	w.do_action({"do": "verb", "verb": "look", "id": "jars"})
	t.check(w.drift == before - 2, "each turn in Now takes two drift away")


func _saves(t, story: Dictionary) -> void:
	var w := World.new(story)
	w.start()
	w.do_action({"do": "go", "dir": "north"})
	w.do_action({"do": "verb", "verb": "touch", "id": "clock"})
	w.do_action({"do": "shift", "layer": "then"})
	var saved: Dictionary = JSON.parse_string(JSON.stringify(w.to_dict()))
	var w2 := World.new(story)
	t.check(w2.from_dict(saved), "a saved story loads")
	t.check(w2.room == "hall" and w2.layer == "then" and "dive" in w2.known and w2.flags.has("met_quill") and w2.drift == w.drift and w2.log.size() == w.log.size(), "it loads where you were, in the same moment, knowing what you knew")
	var w3 := World.new(story)
	t.check(w3.from_dict({"room": "hall"}) and w3.inventory == ["lamp", "nurse_letter"] and w3.layer == "now", "a save missing most fields fills in defaults")
	t.check(not World.new(story).from_dict({"room": "nowhere"}), "a save in an unknown room is refused")
	var w4 := World.new(story)
	w4.from_dict({"room": "study", "layer": "then"})
	t.check(w4.layer == "now", "a saved moment the room doesn't have falls back to Now")
