extends Node
## What the game remembers between rounds: the best card for each course, the best score
## on each hole, and how many rounds and aces there have been. Saved to
## user://records.json (%APPDATA%\BinaryBlender\FarawayGreens\records.json), written to a
## temporary file first with the old copy kept as .bak, so a crash mid-save never loses it
## (stack/11-player-trust.md). Tests and demo runs point `path` elsewhere.

## Version 2: a course is nine holes. The three-hole cards of version 1 can't be compared with
## those, so they're put by in "short", and the best score on each hole carries on.
## Each level of difficulty keeps its own: Easy under the course's id, as before there were
## levels, the rest under "coral:hard" and so on.
const VERSION := 2
const HOLES := 9
const Levels := preload("res://sim/levels.gd")

var path := "user://records.json"
## course id -> {"best": total strokes or 0, "card": [strokes], "holes": [best strokes], "rounds": n}
var courses := {}
var aces := 0


func _ready() -> void:
	load_records()


func reset() -> void:
	courses = {}
	aces = 0


func load_records() -> void:
	for candidate: String in [path, path + ".bak"]:
		reset()
		var json := JSON.new()      # quiet about a broken file, unlike JSON.parse_string
		if FileAccess.file_exists(candidate) and json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary and _read(json.data):
			return
	reset()


## True if `data` was a usable file. Anything out of range is dropped, not trusted.
func _read(data: Dictionary) -> bool:
	if not data.get("courses") is Dictionary:
		return false
	for id: String in data.courses:
		var c: Variant = data.courses[id]
		if c is Dictionary:
			courses[id] = {"best": maxi(0, _whole(c.get("best"))), "card": _scores(c.get("card")), "holes": _scores(c.get("holes")), "rounds": maxi(0, _whole(c.get("rounds")))}
			if c.get("short") is Dictionary:
				courses[id].short = {"best": maxi(0, _whole(c.short.get("best"))), "card": _scores(c.short.get("card"))}
			if _whole(data.get("version")) < 2 and courses[id].card.size() < HOLES:
				if courses[id].best > 0:
					courses[id].short = {"best": courses[id].best, "card": courses[id].card}
				courses[id].best = 0
				courses[id].card = []
	aces = maxi(0, _whole(data.get("aces")))
	return true


func _whole(v: Variant) -> int:
	return int(v) if v is float or v is int else 0


func _scores(v: Variant) -> Array:
	var out := []
	if v is Array:
		for s: Variant in v:
			out.append(clampi(_whole(s), 0, 10))
	return out


func _key(id: String, level: int) -> String:
	return id if level == Levels.EASY else "%s:%s" % [id, Levels.LEVELS[level].id]


func of(id: String, level := Levels.EASY) -> Dictionary:
	return courses.get(_key(id, level), {"best": 0, "card": [], "holes": [], "rounds": 0})


## A hole just finished. True if it's a new best for it.
func hole_done(id: String, hole: int, strokes: int, level := Levels.EASY) -> bool:
	var c := of(id, level)
	while c.holes.size() <= hole:
		c.holes.append(0)
	var better: bool = c.holes[hole] == 0 or strokes < c.holes[hole]
	if better:
		c.holes[hole] = strokes
	if strokes == 1:
		aces += 1
	courses[_key(id, level)] = c
	save_records()
	return better


## A whole round just finished. True if it's a new best card.
func round_done(id: String, card: Array, level := Levels.EASY) -> bool:
	var c := of(id, level)
	var total: int = card.reduce(func(a: int, b: int) -> int: return a + b, 0)
	var better: bool = c.best == 0 or total < c.best
	if better:
		c.best = total
		c.card = card.duplicate()
	c.rounds += 1
	courses[_key(id, level)] = c
	save_records()
	return better


func save_records() -> void:
	var text := JSON.stringify({"version": VERSION, "courses": courses, "aces": aces}, "  ")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Can't write %s.tmp" % path)
		return
	f.store_string(text)
	f.close()
	# A full disk can cut the file short without a word: read it back before trusting it.
	if FileAccess.get_file_as_string(path + ".tmp") != text:
		push_warning("%s.tmp didn't save whole; keeping the old records" % path)
		return
	var real := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(real + ".bak")
		DirAccess.rename_absolute(real, real + ".bak")
	DirAccess.rename_absolute(real + ".tmp", real)
