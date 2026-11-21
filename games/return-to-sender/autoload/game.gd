extends Node
## Game state and scene flow. Autoloaded as `Game`.
##
## Everything that has to survive a scene change or a save lives here, as plain
## data. Rules (stats, damage, XP curves) live in scripts/battle/rules.gd. The
## lead owns this file: ask in your report for changes.

signal party_changed
signal flag_changed(flag: String)
signal scrap_changed
signal inventory_changed

const TITLE_SCENE := "res://scenes/ui/title.tscn"
const AREA_SCENE := "res://scenes/world/area.tscn"
const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
## Real saves. Tests and demo runs switch to TEST_SAVE_DIR (see _ready) so
## they can never leave a stray save in the player's Continue slot.
const SAVE_DIR := "user://saves"
const TEST_SAVE_DIR := "user://test_saves"
var save_dir := SAVE_DIR
const SAVE_SLOTS := 3

# --- saved state ----------------------------------------------------------------

## Robot ids in order. The first two fight; the rest wait in reserve.
var party: Array = []
## Per robot: {"integrity": current HP, "heat": 0, "parts": {slot: part id}}
var robots := {}
## Party-wide progress: level, xp, and whatever the battle rules add
## (e.g. "charge_bonus", "memory_bonus"). Rules read and write it.
var progress := {"level": 1, "xp": 0}
var charge := 0                  # the shared battery, current value
var items := {}                  # item / part / chip id -> count owned
var chips_installed: Array = []  # chip ids using the shared Memory budget
var scrap := 0
var flags := {}                  # story flags: name -> true (or a value)
var area_id := ""
var player_pos := Vector2.ZERO   # [x, z] in the current area
var playtime := 0.0

# --- transient (not saved) --------------------------------------------------------

## The entry point the next area load should use ("" = use player_pos).
var pending_entry := ""
## Set by start_battle for the battle scene: {"encounter", "field_enemy", "can_flee", "lose"}
var battle_request := {}
## Set by end_battle for the area scene: {"outcome": "win"|"lose"|"flee", "rewards": {...}}
var last_battle := {}
## The event to run when the next area finishes loading (new game opening).
var pending_event := ""


func _ready() -> void:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.contains("run_tests") or arg.begins_with("--demo") or arg in ["--ui-demo", "--battle-demo"]:
			# One folder per process: several worktrees run their tests at once.
			save_dir = TEST_SAVE_DIR.path_join(str(OS.get_process_id()))


func _exit_tree() -> void:
	if save_dir != SAVE_DIR:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_dir))   # only if empty


func _process(delta: float) -> void:
	if area_id != "":
		playtime += delta


# --- starting -----------------------------------------------------------------------

func new_game() -> void:
	_reset_transient()
	party = []
	robots = {}
	progress = {"level": 1, "xp": 0}
	items = {}
	chips_installed = []
	scrap = 0
	flags = {}
	playtime = 0.0
	join_party(str(DB.config.get("start_robot", "stamp")))
	charge = 0   # the battle rules fill this to max on first use
	pending_event = str(DB.config.get("start_event", ""))
	goto_area(str(DB.config.get("start_area", "depot_yard")), str(DB.config.get("start_entry", "start")))


# --- flags --------------------------------------------------------------------------

## "name" or "!name" (true when the flag is NOT set). "" is always true.
func check(condition: String) -> bool:
	if condition == "":
		return true
	if condition.begins_with("!"):
		return not flags.has(condition.substr(1))
	return flags.has(condition)


func set_flag(flag: String, value = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag)


func clear_flag(flag: String) -> void:
	flags.erase(flag)
	flag_changed.emit(flag)


# --- party and inventory ----------------------------------------------------------

func join_party(id: String) -> void:
	if id in party:
		return
	party.append(id)
	if not robots.has(id):
		robots[id] = {"integrity": -1, "heat": 0, "parts": {}}   # -1 = full; rules fill it in
	party_changed.emit()


func leave_party(id: String) -> void:
	party.erase(id)
	party_changed.emit()


func give(id: String, count := 1) -> void:
	items[id] = int(items.get(id, 0)) + count
	if items[id] <= 0:
		items.erase(id)
	inventory_changed.emit()


func take(id: String, count := 1) -> bool:
	if int(items.get(id, 0)) < count:
		return false
	give(id, -count)
	return true


func count(id: String) -> int:
	return int(items.get(id, 0))


func add_scrap(amount: int) -> void:
	scrap = maxi(0, scrap + amount)
	scrap_changed.emit()


# --- scene flow ------------------------------------------------------------------------

func goto_area(id: String, entry := "") -> void:
	area_id = id
	pending_entry = entry
	_change_scene(AREA_SCENE)


## opts: "field_enemy" (area enemy id, removed on a win), "can_flee", "lose" ("gameover"|"continue").
## The area scene must store player_pos before calling this.
func start_battle(encounter: String, opts := {}) -> void:
	battle_request = opts.duplicate()
	battle_request["encounter"] = encounter
	last_battle = {}
	_change_scene(BATTLE_SCENE)


## Called by the battle scene when it's over. result: {"outcome": "win"|"lose"|"flee", "rewards": {...}}
func end_battle(result: Dictionary) -> void:
	last_battle = result
	var outcome: String = result.get("outcome", "win")
	if outcome == "win" and battle_request.get("field_enemy", "") != "":
		set_flag("defeated.%s.%s" % [area_id, battle_request.field_enemy])
	if outcome == "lose" and battle_request.get("lose", "gameover") == "gameover":
		game_over()
		return
	pending_entry = ""   # back to where we were
	_change_scene(AREA_SCENE)


func game_over() -> void:
	_reset_transient()
	area_id = ""
	_change_scene(TITLE_SCENE)


## Clears everything that only means something between two scenes, so a
## lost boss fight's parked after-battle commands can't leak into the next
## game or a loaded save.
func _reset_transient() -> void:
	pending_entry = ""
	pending_event = ""
	battle_request = {}
	last_battle = {}
	# Only between-scene state: "world_test"/"world_demo" are run modes that
	# tests and demos set before calling new_game, so they must survive.
	for key in ["world_resume", "refill_charge"]:
		if has_meta(key):
			remove_meta(key)


func _change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("Game: %s doesn't exist yet" % path)
		return
	get_tree().change_scene_to_file.call_deferred(path)


# --- saving ---------------------------------------------------------------------------

func save_game(slot: int) -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var data := {
		"version": 1, "saved_at": int(Time.get_unix_time_from_system()),
		"party": party, "robots": robots, "progress": progress, "charge": charge,
		"items": items, "chips_installed": chips_installed, "scrap": scrap, "flags": flags,
		"area_id": area_id, "player_pos": [player_pos.x, player_pos.y], "playtime": playtime,
	}
	var file := FileAccess.open(_slot_path(slot), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


## {"area_id", "playtime", "saved_at", "party", "level"} for a save menu, or {}.
func save_info(slot: int) -> Dictionary:
	var data := _read_slot(slot)
	if data.is_empty():
		return {}
	return {"area_id": data.get("area_id", ""), "playtime": data.get("playtime", 0.0),
		"saved_at": data.get("saved_at", 0), "party": data.get("party", []),
		"level": data.get("progress", {}).get("level", 1)}


func load_game(slot: int) -> bool:
	var data := _read_slot(slot)
	if data.is_empty():
		return false
	party = data.get("party", [])
	robots = data.get("robots", {})
	progress = data.get("progress", {"level": 1, "xp": 0})
	charge = int(data.get("charge", 0))
	items = data.get("items", {})
	chips_installed = data.get("chips_installed", [])
	scrap = int(data.get("scrap", 0))
	flags = data.get("flags", {})
	playtime = float(data.get("playtime", 0.0))
	var pos: Array = data.get("player_pos", [0, 0])
	player_pos = Vector2(pos[0], pos[1])
	_reset_transient()
	goto_area(str(data.get("area_id", DB.config.get("start_area", ""))), "")
	return true


func _read_slot(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_slot_path(slot))) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


func _slot_path(slot: int) -> String:
	return save_dir.path_join("slot_%d.json" % slot)
