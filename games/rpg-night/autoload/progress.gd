extends Node
## Persistent local RPG campaign ledger (%APPDATA%\BinaryBlender\RPGNight).

var save_path := "user://progress.cfg"
var records: Dictionary = {} # module_id -> {"clears": int, "runs": int, "best_gold": int}


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	var raw: Variant = cfg.get_value("rpg", "records", {})
	if typeof(raw) == TYPE_DICTIONARY:
		records = raw


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("rpg", "records", records)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_path.get_base_dir()))
	cfg.save(save_path)


func get_record(module_id: String) -> Dictionary:
	var rec: Variant = records.get(module_id, null)
	if typeof(rec) == TYPE_DICTIONARY:
		return rec as Dictionary
	return {"clears": 0, "runs": 0, "best_gold": 0}


func record_result(module_id: String, won: bool, gold: int) -> void:
	var rec := get_record(module_id).duplicate()
	rec["runs"] = int(rec.get("runs", 0)) + 1
	if won:
		rec["clears"] = int(rec.get("clears", 0)) + 1
	rec["best_gold"] = maxi(int(rec.get("best_gold", 0)), gold)
	records[module_id] = rec
	save_progress()
