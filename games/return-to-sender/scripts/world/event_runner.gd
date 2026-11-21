extends Node
## Plays event command lists (docs/architecture.md, "data/events"). An event is
## an id from DB.events or an inline Array of commands.
##
## While anything runs, the area is busy (player frozen, enemies held). A
## "battle" or "goto" ends the run: the scene changes. For a battle, every
## command still to come (including the rest of any enclosing if/choice) is
## parked on Game as meta "world_resume" and the area plays it on return.

const COMMANDS := ["say", "choice", "flag", "unflag", "if", "join", "leave", "give", "take",
	"scrap", "battle", "goto", "move", "face", "wait", "shake", "fade", "sfx", "music",
	"title", "heal", "save", "show", "hide", "shop"]

var area   # the area node (area.gd)
## Tests: no waiting anywhere.
var fast := false
## Kinds of command run, in order (tests read it).
var history: Array = []

var _depth := 0
var _halt := false
var _stack: Array = []   # [{"cmds": Array, "i": int}] innermost last


func is_running() -> bool:
	return _depth > 0


func run(event) -> void:
	var commands := resolve(event)
	if commands.is_empty():
		return
	if _depth == 0:
		_halt = false
	_depth += 1
	area.set_busy(true)
	await _exec(commands)
	_depth -= 1
	if _depth == 0:
		area.dialogue.close()
		area.end_talk()
		if not _halt:
			area.set_busy(false)


static func resolve(event) -> Array:
	if event is Array:
		return event
	if event is String and event != "":
		var commands: Array = DB.event(event)
		if commands.is_empty():
			push_warning("Event %s doesn't exist" % event)
		return commands
	return []


func _exec(commands: Array) -> void:
	var frame := {"cmds": commands, "i": 0}
	_stack.append(frame)
	while int(frame["i"]) < commands.size() and not _halt:
		var command = commands[int(frame["i"])]
		frame["i"] = int(frame["i"]) + 1
		if command is Dictionary:
			await _do(command)
		else:
			push_warning("Event: not a command: %s" % str(command))
	_stack.pop_back()


## Everything still to run after the current command, innermost first.
func _remaining() -> Array:
	var rest := []
	for k in range(_stack.size() - 1, -1, -1):
		var frame: Dictionary = _stack[k]
		var cmds: Array = frame.cmds
		rest.append_array(cmds.slice(int(frame["i"])))
	return rest


func _kind(c: Dictionary) -> String:
	for key in COMMANDS:
		if c.has(key):
			return key
	return ""


func _do(c: Dictionary) -> void:
	var kind := _kind(c)
	history.append(kind if kind != "" else "?")
	match kind:
		"say":
			area.focus_speaker(str(c.say))
			await area.dialogue.say(str(c.say), str(c.get("text", "")), str(c.get("portrait", "")))
		"choice":
			var options: Array = c.choice
			var labels := []
			for option in options:
				labels.append(option[0] if option is Array else str(option))
			var picked: int = await area.dialogue.choose(labels)
			var chosen = options[picked]
			if chosen is Array and chosen.size() > 1:
				await _exec(resolve(chosen[1]))
		"flag":
			Game.set_flag(str(c.flag), c.get("value", true))
		"unflag":
			Game.clear_flag(str(c.unflag))
		"if":
			var branch: Array = c.get("then", []) if cond(str(c["if"])) else c.get("else", [])
			await _exec(branch)
		"join":
			var id := str(c.join)
			Game.join_party(id)
			area.hide_actor_if_present(id)
			area.refresh_party()
			area.dialogue.close()
			Audio.sfx("item")
			await area.hud.banner("%s joined the party" % robot_name(id))
		"leave":
			var id := str(c.leave)
			Game.leave_party(id)
			area.refresh_party()
			area.dialogue.close()
			await area.hud.banner("%s left the party" % robot_name(id))
		"give":
			var id := str(c.give)
			var n := int(c.get("count", 1))
			Game.give(id, n)
			Audio.sfx("item")
			area.dialogue.close()
			await area.hud.banner("Got %s%s" % [thing_name(id), " ×%d" % n if n > 1 else ""])
		"take":
			Game.take(str(c.take), int(c.get("count", 1)))
		"scrap":
			var amount := int(c.scrap)
			Game.add_scrap(amount)
			Audio.sfx("scrap")
			area.hud.toast("%+d Scrap" % amount)
		"battle":
			_halt = true
			area.event_battle(str(c.battle), str(c.get("lose", "gameover")), _remaining())
		"goto":
			_halt = true
			await area.go(str(c.goto), str(c.get("entry", "")))
		"move":
			var to: Array = c.get("to", [0, 0])
			await area.move_actor(str(c.move), Vector2(float(to[0]), float(to[1])), float(c.get("time", 1.0)))
		"face":
			area.face_actor(str(c.face), str(c.get("dir", "right")))
		"wait":
			await _sleep(float(c.wait))
		"shake":
			area.shake(float(c.shake))
		"fade":
			if str(c.fade) == "out":
				await area.hud.fade_out()
			else:
				await area.hud.fade_in()
		"sfx":
			Audio.sfx(str(c.sfx))
		"music":
			Audio.music(str(c.music))
		"title":
			area.dialogue.close()
			await area.hud.title_card(str(c.title), str(c.get("subtitle", "")))
		"heal":
			area.heal_party()
		"save":
			area.dialogue.close()
			await area.open_save()
		"show":
			area.set_actor_visible(str(c.show), true)
		"hide":
			area.set_actor_visible(str(c.hide), false)
		"shop":
			area.dialogue.close()
			await area.open_shop(str(c.shop))
		_:
			push_warning("Event: unknown command, skipped: %s" % str(c))


func _sleep(seconds: float) -> void:
	if fast:
		await get_tree().process_frame
	else:
		await get_tree().create_timer(seconds).timeout


## A condition: "flag", "!flag", "item:oil_can" (owned), "!item:oil_can", "" (always).
static func cond(condition: String) -> bool:
	var negate := condition.begins_with("!")
	var body := condition.substr(1) if negate else condition
	var result: bool
	if body.begins_with("item:"):
		result = Game.count(body.substr(5)) > 0
	elif body.begins_with("scrap:"):
		result = Game.scrap >= int(body.substr(6))
	else:
		result = Game.check(body)
	return result != negate if body != "" else true


static func robot_name(id: String) -> String:
	return str(DB.party.get(id, {}).get("name", id.to_upper()))


static func thing_name(id: String) -> String:
	for table in [DB.items, DB.parts, DB.chips]:
		if table.has(id):
			return str(table[id].get("name", id.capitalize()))
	return id.capitalize()
