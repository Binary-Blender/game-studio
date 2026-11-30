extends RefCounted
## The story's rules and state: where you are, in which moment, what you carry, what you
## know. It reads data/story.json (docs/architecture.md, "Story data") and answers every
## player action with BBCode text for the page. No nodes, no drawing: the play screen
## (scripts/game.gd) clicks, this decides, and tests drive it directly.
##
## Every action is one call (do_action) with a small dictionary, the same one a click
## makes, so the walkthrough test plays exactly as a player does:
##   {"do": "look"}                      describe the room again
##   {"do": "go", "dir": "north"}        take an exit
##   {"do": "travel", "room": "kitchen"} walk to a visited room (the map)
##   {"do": "shift", "layer": "then"}    change moment (the layer buttons)
##   {"do": "verb", "verb": "take", "id": "key"}   act on a thing, person or item
##   {"do": "use", "item": "key", "id": "desk"}    use a carried item on something
##   {"do": "hint"}                      talk to Quill

const NOW := "now"
## Layer -> the tradition that opens it, and its name on the buttons and in the header.
const LAYERS := {"now": {"ability": "", "name": "Now"}, "then": {"ability": "dive", "name": "Then"}}
const DIRS := ["north", "south", "east", "west", "up", "down"]
const LOG_KEEP := 80
## Drift at which the meter warns you, below the limit.
const WARN_AT := 5
const THING_COLOUR := "e8b867"
const EXIT_COLOUR := "9cc3e6"
const ITEM_COLOUR := "c9a6f0"
## The room's name at the top of its description, at normal text size.
const HEADING_SIZE := 27

var data: Dictionary

# --- state (to_dict/from_dict) ---
var room := ""
var layer := NOW
var inventory: Array = []   # item ids, oldest first
var places := {}            # item id -> "room:layer", "inv" or "gone"
var flags := {}
var known: Array = []       # abilities: "dive"
var notes: Array = []       # note ids, in the order learned
var reclaimed: Array = []
var visited := {}
var drift := 0
var turns := 0
var ended := ""             # "" or the ending's id ("act1")
## The page so far: [{"echo": what you did, "text": BBCode, "at": "room:layer" after it}],
## newest last.
var log: Array = []

## Sounds asked for by the last action (the screen plays and clears them).
var sounds: Array = []
## The last action moved you to another room or moment (the picture changes).
var scene_changed := false

var _pending_go := ""


func _init(story: Dictionary) -> void:
	data = story


static func load_story(path := "res://data/story.json") -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## A new story from the beginning. Returns the opening text (also logged).
func start() -> String:
	var s: Dictionary = data.start
	room = s.room
	layer = s.layer
	inventory = s.items.duplicate()
	places = {}
	for id: String in data.items:
		places[id] = str(data.items[id].get("home", "gone"))
	for id: String in inventory:
		places[id] = "inv"
	flags = {}
	known = []
	notes = s.get("notes", []).duplicate()
	reclaimed = []
	visited = {room: true}
	drift = 0
	turns = 0
	ended = ""
	log = []
	sounds = []
	scene_changed = true
	var text := "[i]%s[/i]\n\n%s" % [s.get("intro", ""), describe()]
	_log("", text)
	return text


# --- one action ---------------------------------------------------------------------------

## Does what a click asks and returns the text for the page; also logged with its echo.
func do_action(action: Dictionary) -> String:
	sounds = []
	scene_changed = false
	if ended != "":
		return ""
	var text := ""
	var turn := true
	match str(action.get("do", "")):
		"look":
			text = describe()
			turn = false
		"go":
			text = _go(str(action.get("dir", "")))
		"travel":
			text = _travel(str(action.get("room", "")))
		"shift":
			text = _shift(str(action.get("layer", NOW)))
		"verb":
			text = _verb(str(action.get("verb", "")), str(action.get("id", "")))
		"use":
			text = _use(str(action.get("item", "")), str(action.get("id", "")))
		"hint":
			text = _verb("talk", "quill")
		_:
			return ""
	if _pending_go != "":
		var dir := _pending_go
		_pending_go = ""
		text += "\n\n" + _go(dir)
	if turn and ended == "":
		turns += 1
		text = _drift(text)
	_log(echo(action), text)
	return text


## What an action says it is, for the page ("Take the brass key").
func echo(action: Dictionary) -> String:
	match str(action.get("do", "")):
		"look":
			return "Look around"
		"go":
			var dir := str(action.get("dir", ""))
			return "Go " + dir
		"travel":
			return "Go to " + room_name(str(action.get("room", "")))
		"shift":
			return "Dive into Then" if action.get("layer") == "then" else "Return to Now"
		"verb":
			var verb := str(action.get("verb", ""))
			return "%s %s" % [verb_label(verb), the(str(action.get("id", "")))]
		"use":
			return "Use %s on %s" % [the(str(action.get("item", ""))), the(str(action.get("id", "")))]
		"hint":
			return "Talk to Quill"
	return ""


# --- what's here ----------------------------------------------------------------------------

func here() -> String:
	return "%s:%s" % [room, layer]


func room_data(id := "") -> Dictionary:
	return data.rooms.get(room if id == "" else id, {})


func layer_data(id := "", lay := "") -> Dictionary:
	return room_data(id).get(layer if lay == "" else lay, {})


func room_name(id := "") -> String:
	return str(room_data(id).get("name", id))


func image() -> String:
	return str(layer_data().get("image", ""))


## The moments you could shift to from here, now (known traditions only), Now first.
func layers_here() -> Array:
	var out := []
	for lay: String in LAYERS:
		if room_data().has(lay) and (LAYERS[lay].ability == "" or LAYERS[lay].ability in known):
			out.append(lay)
	return out


## The moments you know how to reach at all (for the layer buttons).
func layers_known() -> Array:
	var out := []
	for lay: String in LAYERS:
		if LAYERS[lay].ability == "" or LAYERS[lay].ability in known:
			out.append(lay)
	return out


func exits() -> Dictionary:
	return layer_data().get("exits", {})


## Directions you can try from here: open exits and the blocked ones (with their reason).
func directions() -> Array:
	var out := []
	for dir: String in DIRS:
		if exits().has(dir) or layer_data().get("blocked", {}).has(dir):
			out.append(dir)
	return out


func drift_max() -> int:
	return int(data.get("drift_max", 20))


## A thing you can act on, by id: a thing in this room and moment, an item lying here,
## a person who is with you, or an item you carry. {} if none.
func find(id: String) -> Dictionary:
	var things: Dictionary = layer_data().get("things", {})
	if things.has(id) and check(str(things[id].get("if", ""))):
		return {"kind": "thing", "data": things[id]}
	if data.items.has(id) and places.get(id) == here():
		return {"kind": "item", "data": data.items[id]}
	if data.items.has(id) and places.get(id) == "inv":
		return {"kind": "carried", "data": data.items[id]}
	var people: Dictionary = data.get("people", {})
	if people.has(id) and check(str(people[id].get("if", ""))):
		return {"kind": "person", "data": people[id]}
	return {}


func name_of(id: String) -> String:
	for source: Dictionary in [layer_data().get("things", {}), data.items, data.get("people", {})]:
		if source.has(id):
			return str(source[id].get("name", id))
	return id


## "the brass key"; people go by their names ("Quill", "Ottilie").
func the(id: String) -> String:
	var name := name_of(id)
	if name.length() > 0 and name[0] == name[0].to_upper() and name[0] != name[0].to_lower():
		return name
	return "the " + name


func verb_label(verb: String) -> String:
	return str(data.get("verbs", {}).get(verb, verb.capitalize()))


## What a click on this thing offers, in the order of data.verbs. "use" (pick it up to
## use on something) and "drop" only for things you carry.
func verbs_for(id: String) -> Array:
	var found := find(id)
	if found.is_empty():
		return []
	var thing: Dictionary = found.data
	var out := []
	for verb: String in data.get("verbs", {}):
		var offered := false
		match verb:
			"look":
				offered = true
			"take":
				offered = found.kind == "item" or (thing.has("take") and found.kind != "carried")
			"use", "drop":
				offered = found.kind == "carried"
			_:
				offered = thing.has(verb) or thing.get("verbs", {}).has(verb)
		if offered:
			out.append(verb)
	return out


# --- conditions and rules -----------------------------------------------------------------

## True when every space-separated token holds: flag:x, has:item, here:item, know:dive,
## visited:room, reclaimed:id, layer:then; "!" in front negates. "" is always true.
func check(cond: String) -> bool:
	for token: String in cond.split(" ", false):
		var negate := token.begins_with("!")
		var t := token.trim_prefix("!")
		var kind := t.get_slice(":", 0)
		var arg := t.get_slice(":", 1)
		var ok := false
		match kind:
			"flag": ok = flags.has(arg)
			"has": ok = places.get(arg) == "inv"
			"here": ok = places.get(arg) == here()
			"know": ok = arg in known
			"visited": ok = visited.has(arg)
			"reclaimed": ok = arg in reclaimed
			"layer": ok = layer == arg
			_: push_warning("Unknown condition " + token)
		if ok == negate:
			return false
	return true


## Runs a rule (a string, a {if, say, do}, or a list of them: the first that holds) and
## returns what it says, or "" if none held.
func run(rule) -> String:
	if rule is String:
		return rule
	if rule is Dictionary:
		if not check(str(rule.get("if", ""))):
			return ""
		for effect: String in rule.get("do", []):
			_effect(effect)
		return str(rule.get("say", ""))
	if rule is Array:
		for r in rule:
			if r is String:
				return r
			if r is Dictionary and check(str(r.get("if", ""))):
				return run(r)
	return ""


func _effect(effect: String) -> void:
	var kind := effect.get_slice(":", 0)
	var arg := effect.substr(kind.length() + 1)
	match kind:
		"set": flags[arg] = true
		"clear": flags.erase(arg)
		"learn":
			if not arg in known:
				known.append(arg)
		"note":
			if not arg in notes:
				notes.append(arg)
		"reclaim":
			if not arg in reclaimed:
				reclaimed.append(arg)
		"give": _place(arg, "inv")
		"lose": _place(arg, "gone")
		"sound": sounds.append(arg)
		"go": _pending_go = arg
		"end": ended = arg
		_: push_warning("Unknown effect " + effect)


func _place(item: String, where: String) -> void:
	places[item] = where
	inventory.erase(item)
	if where == "inv":
		inventory.append(item)


# --- the room's text ------------------------------------------------------------------------

## The room in this moment: its name and moment, its text with links, anything left here.
func describe() -> String:
	var lay: Dictionary = layer_data()
	var parts := PackedStringArray()
	# HEADING_SIZE is swapped for the scaled size when the page is drawn (game.gd).
	parts.append("[font_size=%d][b][color=#f1d9a6]%s[/color][/b][/font_size]   [color=#8d93a8]· %s[/color]" % [HEADING_SIZE, room_name(), LAYERS[layer].name])
	var linked := []
	for seg in lay.get("text", []):
		var text := ""
		if seg is String:
			text = seg
		elif seg is Dictionary and check(str(seg.get("if", ""))):
			text = str(seg.get("text", ""))
		if text != "":
			parts.append(markup(text, linked))
	for id: String in data.items:
		if places.get(id) == here() and not id in linked:
			parts.append(markup("You left the [%s|%s] here." % [name_of(id), id], linked))
	if flags.has("met_quill") and not "quill" in linked:
		parts.append(markup("[Quill|quill] rides on the handle of your lamp, watching everything.", linked))
	return "\n\n".join(parts)


## Story markup to BBCode: [shown|id] links a thing, [shown|>dir] an exit. `linked`
## collects the ids linked, so describe() knows what still needs a line.
func markup(text: String, linked: Array = []) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var open := text.find("[", i)
		if open < 0:
			out += text.substr(i)
			break
		var close := text.find("]", open)
		var bar := text.find("|", open)
		if close < 0 or bar < 0 or bar > close:
			out += text.substr(i)
			break
		out += text.substr(i, open - i)
		var shown := text.substr(open + 1, bar - open - 1)
		var target := text.substr(bar + 1, close - bar - 1)
		if target.begins_with(">"):
			out += "[url=g:%s][color=#%s]%s[/color][/url]" % [target.substr(1), EXIT_COLOUR, shown]
		else:
			linked.append(target)
			var colour := ITEM_COLOUR if data.items.has(target) else THING_COLOUR
			out += "[url=t:%s][color=#%s]%s[/color][/url]" % [target, colour, shown]
		i = close + 1
	return out


# --- actions --------------------------------------------------------------------------------

func _go(dir: String) -> String:
	var lay := layer_data()
	if lay.get("exits", {}).has(dir):
		return _enter(str(lay.exits[dir]))
	if lay.get("blocked", {}).has(dir):
		return markup(str(lay.blocked[dir]))
	return "You can’t go that way."


func _enter(id: String) -> String:
	room = id
	visited[id] = true
	scene_changed = true
	# Described as you find it, before whatever happens on arrival changes it.
	var text := describe()
	var said := run(layer_data().get("enter", []))
	if said != "":
		text += "\n\n" + markup(said)
	return text


## Walks to a visited room by the shortest way through visited rooms in this moment.
func _travel(id: String) -> String:
	if id == room:
		return describe()
	if not visited.has(id):
		return "You haven’t been there."
	var path := route(id)
	if path.is_empty():
		return "From this moment you can’t find a way there. (Some ways are only open in another moment.)"
	return "You make your way through the house.\n\n" + _enter(id)


## The rooms to pass through (ending with `id`) from here in this moment, or [].
func route(id: String) -> Array:
	var came := {room: ""}
	var queue := [room]
	while not queue.is_empty():
		var at: String = queue.pop_front()
		if at == id:
			var path := []
			while at != room:
				path.push_front(at)
				at = came[at]
			return path
		var exits_at: Dictionary = data.rooms[at].get(layer, {}).get("exits", {})
		for dir: String in exits_at:
			var next := str(exits_at[dir])
			if not came.has(next) and visited.has(next) and data.rooms[next].has(layer):
				came[next] = at
				queue.append(next)
	return []


func _shift(to: String) -> String:
	if to == layer:
		return "You’re already in this moment."
	if not LAYERS.has(to):
		return ""
	var ability: String = LAYERS[to].ability
	if ability != "" and not ability in known:
		return "You don’t know how to reach that moment yet."
	if not room_data().has(to):
		return markup(str(room_data().get("dive_no", "This place has no other moment to sink into.")))
	layer = to
	scene_changed = true
	sounds.append("shift")
	var lead := "You let go, and sink. The air warms; the light turns gold." if to != NOW \
		else "You come up through the years like a swimmer, into the cold and the dark."
	var said := run(layer_data().get("enter", []))
	return lead + "\n\n" + describe() + ("\n\n" + markup(said) if said != "" else "")


func _verb(verb: String, id: String) -> String:
	var found := find(id)
	if found.is_empty():
		return "You don’t see that here."
	var thing: Dictionary = found.data
	if verb == "take" and found.kind == "item":
		if not check(str(thing.get("take_if", ""))):
			return markup(str(thing.get("take_no", "You can’t take that.")))
		_place(id, "inv")
		sounds.append("take")
		return markup(str(thing.get("taken", "Taken.")))
	if verb == "take" and found.kind == "carried":
		return "You already have it."
	if verb == "drop" and found.kind == "carried":
		_place(id, here())
		return "You put %s down." % the(id)
	var rule = thing.get(verb, thing.get("verbs", {}).get(verb))
	var said := run(rule) if rule != null else ""
	if said == "":
		return "You see nothing special about %s." % the(id) if verb == "look" else "Nothing happens."
	return markup(said)


func _use(item: String, id: String) -> String:
	if places.get(item) != "inv":
		return "You aren’t carrying that."
	if item == id:
		return "You turn %s over in your hands." % the(item)
	var found := find(id)
	if found.is_empty():
		return "You don’t see that here."
	var said := run(found.data.get("use:" + item, found.data.get("use")))
	if said == "":
		return "You can’t see how %s would help with %s." % [the(item), the(id)]
	return markup(said)


## A turn has passed: drift rises outside Now, falls in it. At the limit you're pulled up
## to Now and unreclaimed memory-things you carry go home.
func _drift(text: String) -> String:
	if layer == NOW:
		drift = maxi(0, drift - 2)
		return text
	drift += 1
	if drift == drift_max() - WARN_AT:
		text += "\n\n[color=#c98fa0]Your edges feel thin. You’ve been in this moment a long time. (Drift %d of %d.)[/color]" % [drift, drift_max()]
	if drift < drift_max():
		return text
	drift = 0
	layer = NOW
	scene_changed = true
	sounds.append("shift")
	var lost := []
	for id: String in inventory.duplicate():
		if data.items[id].get("memory", false) and not id in reclaimed:
			_place(id, str(data.items[id].home))
			lost.append(the(id))
	var msg := "[color=#c98fa0]The moment goes thin as paper and tears, and you are falling upward into the cold. You come to in the Now, dizzy, your hands emptier than they were.[/color]"
	if not lost.is_empty():
		msg += "\n\n[color=#c98fa0]%s slipped back into %s moment.[/color]" % [_list(lost),"its" if lost.size() == 1 else "their"]
	return text + "\n\n" + msg + "\n\n" + describe()


static func _list(names: Array) -> String:
	var s: String = " and ".join(names)
	return s.substr(0, 1).to_upper() + s.substr(1)


func _log(echo_text: String, text: String) -> void:
	log.append({"echo": echo_text, "text": text, "at": here()})
	while log.size() > LOG_KEEP:
		log.pop_front()


# --- saving ---------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"room": room, "layer": layer, "inventory": inventory.duplicate(), "places": places.duplicate(),
		"flags": flags.keys(), "known": known.duplicate(), "notes": notes.duplicate(),
		"reclaimed": reclaimed.duplicate(), "visited": visited.keys(), "drift": drift,
		"turns": turns, "ended": ended, "log": log.duplicate(true)}


## Loads a saved story; anything missing or unknown falls back to the start's value.
func from_dict(d: Dictionary) -> bool:
	start()
	var saved_room := str(d.get("room", room))
	if not data.rooms.has(saved_room):
		return false
	room = saved_room
	var saved_layer := str(d.get("layer", NOW))
	layer = saved_layer if room_data().has(saved_layer) and LAYERS.has(saved_layer) else NOW
	for id in d.get("places", {}):
		if data.items.has(id):
			places[id] = str(d.places[id])
	inventory = []
	for id in d.get("inventory", []):
		if data.items.has(id) and places.get(id) == "inv":
			inventory.append(id)
	for id: String in places:  # an item marked carried but missing from the list
		if places[id] == "inv" and not id in inventory:
			inventory.append(id)
	flags = {}
	for f in d.get("flags", []):
		flags[str(f)] = true
	known = Array(d.get("known", [])).map(func(x): return str(x))
	notes = Array(d.get("notes", notes)).map(func(x): return str(x)).filter(func(x): return data.notes.has(x))
	reclaimed = Array(d.get("reclaimed", [])).map(func(x): return str(x))
	visited = {room: true}
	for r in d.get("visited", []):
		if data.rooms.has(str(r)):
			visited[str(r)] = true
	drift = clampi(int(d.get("drift", 0)), 0, drift_max() - 1)
	turns = int(d.get("turns", 0))
	ended = str(d.get("ended", ""))
	var saved_log = d.get("log", [])
	log = saved_log.duplicate(true) if saved_log is Array and not saved_log.is_empty() else log
	scene_changed = true
	return true
