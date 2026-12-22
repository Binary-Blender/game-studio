extends Node
## What Scrapwing remembers between runs: the high-score table (top 10), the furthest
## stage reached (for practice from the title) and the last difficulty picked. Saved to
## user://records.json (%APPDATA%\BinaryBlender\Scrapwing\records.json), written to a
## temporary file first and the old copy kept as .bak, so a crash mid-save never loses
## the table (stack/11-player-trust.md). Tests and demo runs point `path` elsewhere.

const VERSION := 1
const TABLE_SIZE := 10

var path := "user://records.json"
## [{score, difficulty, stage (the stage number reached), cleared (bool), date}], best first.
var scores: Array = []
## The highest stage number reached (1 = only Stage 1).
var reached := 1
var difficulty := "normal"


func _ready() -> void:
	load_records()


func reset() -> void:
	scores = []
	reached = 1
	difficulty = "normal"


func load_records() -> void:
	reset()
	for candidate: String in [path, path + ".bak"]:
		var data = JSON.parse_string(FileAccess.get_file_as_string(candidate)) if FileAccess.file_exists(candidate) else null
		if data is Dictionary and _read(data):
			return
	reset()


## True if `data` was a usable records file (its values are clamped into range).
func _read(data: Dictionary) -> bool:
	if not data.has("scores") or not data.scores is Array:
		return false
	var out := []
	for s in data.scores:
		if not s is Dictionary or not s.has("score"):
			continue
		out.append({
			"score": maxi(0, int(s.score)),
			"difficulty": str(s.get("difficulty", "normal")) if str(s.get("difficulty", "")) in ["easy", "normal", "hard"] else "normal",
			"stage": clampi(int(s.get("stage", 1)), 1, 8),
			"cleared": bool(s.get("cleared", false)),
			"date": str(s.get("date", "")),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	scores = out.slice(0, TABLE_SIZE)
	reached = clampi(int(data.get("reached", 1)), 1, 8)
	difficulty = str(data.get("difficulty", "normal")) if str(data.get("difficulty", "")) in ["easy", "normal", "hard"] else "normal"
	return true


func save_records() -> void:
	var text := JSON.stringify({"version": VERSION, "scores": scores, "reached": reached, "difficulty": difficulty}, "  ")
	var dir := ProjectSettings.globalize_path(path.get_base_dir())
	DirAccess.make_dir_recursive_absolute(dir)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Can't write %s" % tmp)
		return
	f.store_string(text)
	f.close()
	var real := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(real + ".bak")
		DirAccess.rename_absolute(real, real + ".bak")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), real)


## The best score so far (0 with an empty table).
func best() -> int:
	return int(scores[0].score) if not scores.is_empty() else 0


## Where a score would land in the table (0 = top), or -1 if it wouldn't make it.
func rank_of(score: int) -> int:
	if score <= 0:
		return -1
	for i in scores.size():
		if score > int(scores[i].score):
			return i
	return scores.size() if scores.size() < TABLE_SIZE else -1


## Adds a finished run; returns its place in the table (0 = top) or -1. Saves.
func record(score: int, difficulty_id: String, stage: int, cleared: bool) -> int:
	var rank := rank_of(score)
	reached = maxi(reached, clampi(stage, 1, 8))
	if rank >= 0:
		scores.insert(rank, {"score": score, "difficulty": difficulty_id, "stage": stage, "cleared": cleared, "date": Time.get_date_string_from_system()})
		scores = scores.slice(0, TABLE_SIZE)
	save_records()
	return rank


func delete_files() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
