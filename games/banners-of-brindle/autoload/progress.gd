extends Node
## Persistent local save for Banners of Brindle (%APPDATA%\BinaryBlender\BannersOfBrindle).

var save_path := "user://progress.cfg"
var wins: int = 0
var losses: int = 0
var wins_by_count: Dictionary = {"2": 0, "3": 0, "4": 0}


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	wins = int(cfg.get_value("stats", "wins", 0))
	losses = int(cfg.get_value("stats", "losses", 0))
	var by_c: Variant = cfg.get_value("stats", "wins_by_count", {})
	if typeof(by_c) == TYPE_DICTIONARY:
		wins_by_count = by_c


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "wins", wins)
	cfg.set_value("stats", "losses", losses)
	cfg.set_value("stats", "wins_by_count", wins_by_count)
	cfg.save(save_path)


func record_result(won: bool, player_count: int) -> void:
	if won:
		wins += 1
		var k := str(player_count)
		wins_by_count[k] = int(wins_by_count.get(k, 0)) + 1
	else:
		losses += 1
	save_progress()
