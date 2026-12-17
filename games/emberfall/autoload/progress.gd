extends Node
## Persistent local save for Emberfall Miniatures (%APPDATA%\BinaryBlender\EmberfallMiniatures).
## Stores skirmish win/loss record, Saturday Store Cup trophies, and custom saved warband lists.

var save_path := "user://progress.cfg"
var wins: int = 0
var losses: int = 0
var cups: int = 0
var saved_lists: Dictionary = {}


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	wins = int(cfg.get_value("stats", "wins", 0))
	losses = int(cfg.get_value("stats", "losses", 0))
	cups = int(cfg.get_value("stats", "cups", 0))
	var lists_val: Variant = cfg.get_value("armies", "saved_lists", {})
	if typeof(lists_val) == TYPE_DICTIONARY:
		saved_lists = lists_val


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "wins", wins)
	cfg.set_value("stats", "losses", losses)
	cfg.set_value("stats", "cups", cups)
	cfg.set_value("armies", "saved_lists", saved_lists)
	cfg.save(save_path)


func record_result(won: bool, won_cup: bool = false) -> void:
	if won:
		wins += 1
	else:
		losses += 1
	if won_cup:
		cups += 1
	save_progress()


func save_army_list(faction: String, list: Array) -> void:
	saved_lists[faction] = list.duplicate()
	save_progress()
