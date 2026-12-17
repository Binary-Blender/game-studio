extends RefCounted
## Arcade's library: reading manifests, finding installed and source games, and
## working out what to launch. Everything here runs without a screen.

const Library := preload("res://library.gd")
const ROOT := "user://test_library"


func run(t) -> void:
	_manifest_parsing(t)
	_scan_merges_installed_and_source(t)
	_launch_command(t)
	_repo_detection(t)


func _manifest_parsing(t) -> void:
	var game := Library.parse_manifest('{"id": "robo-quest", "title": "Robo Quest", "version": "1.2.0"}')
	t.check(game.id == "robo-quest", "a valid manifest keeps its id")
	t.check(game.developer == "Binary Blender", "developer defaults to the studio")
	t.check(game.accent == "#e0812f", "a missing accent gets the default")
	t.check(game.shelf == "studio", "a missing shelf defaults to studio")
	t.check(Library.parse_manifest('{"id": "ef", "title": "Emberfall", "shelf": "kettle-creek"}').shelf == "kettle-creek", "kettle-creek shelf is preserved")
	t.check(Library.parse_manifest('{"id": "ef", "title": "Emberfall", "shelf": "unknown"}').shelf == "studio", "an unknown shelf falls back to studio")
	var sample := [{"id": "a", "shelf": "studio"}, {"id": "b", "shelf": "kettle-creek"}]
	t.check(Library.filter_shelf(sample, "studio").size() == 1, "filter_shelf keeps studio games")
	t.check(Library.filter_shelf(sample, "kettle-creek").size() == 1, "filter_shelf keeps kettle-creek games")
	t.check(Library.parse_manifest('{"title": "No Id"}').is_empty(), "a manifest without an id is rejected")
	t.check(Library.parse_manifest('{"id": "x", "title": ""}').is_empty(), "a manifest without a title is rejected")
	t.check(Library.parse_manifest('{"id": "Bad Id!", "title": "T"}').is_empty(), "an id with spaces or capitals is rejected")
	t.check(Library.parse_manifest('not json').is_empty(), "broken JSON is rejected")
	t.check(Library.parse_manifest('[1, 2]').is_empty(), "a manifest that isn't an object is rejected")
	t.check(Library.parse_manifest('{"id": "a", "title": "A", "accent": "nope"}').accent == "#e0812f", "a bad accent colour falls back")


func _scan_merges_installed_and_source(t) -> void:
	var root := ProjectSettings.globalize_path(ROOT)
	_rmdir(root)
	_write(root + "/library/alpha/game.json", '{"id": "alpha", "title": "Alpha", "exe": "Alpha.exe", "cover": "cover.png"}')
	_write(root + "/library/broken/game.json", '{oops')
	_write(root + "/repo/games/alpha/game.json", '{"id": "alpha", "title": "Alpha (source)"}')
	_write(root + "/repo/games/beta/game.json", '{"id": "beta", "title": "beta"}')
	var games := Library.scan(root + "/library", root + "/repo")
	t.check(games.size() == 2, "two games found, the broken manifest skipped (got %d)" % games.size())
	if games.size() == 2:
		t.check(games[0].id == "alpha" and games[1].id == "beta", "sorted by title")
		t.check(games[0].title == "Alpha", "the installed manifest wins over the source one")
		t.check(games[0].install_dir.ends_with("library/alpha") and games[0].dev_dir.ends_with("games/alpha"), "both copies recorded")
		t.check(games[0].cover_path.ends_with("library/alpha/cover.png"), "the cover resolves beside the manifest")
		t.check(games[1].install_dir == "" and games[1].dev_dir != "", "a source-only game")
	t.check(Library.scan(root + "/nowhere", "").is_empty(), "a missing library folder is just empty")
	_rmdir(root)


func _launch_command(t) -> void:
	var game := {"install_dir": "C:/nope", "exe": "Game.exe", "dev_dir": "C:/src/game"}
	t.check(Library.launch_command(game, false, "").is_empty(), "a missing exe can't launch")
	var dev := Library.launch_command(game, true, "C:/godot.exe")
	t.check(dev.path == "C:/godot.exe" and dev.args == PackedStringArray(["--path", "C:/src/game"]), "source runs through Godot --path")
	t.check(Library.launch_command(game, true, "").is_empty(), "no Godot binary, no source launch")


func _repo_detection(t) -> void:
	var root := ProjectSettings.globalize_path(ROOT)
	_rmdir(root)
	DirAccess.make_dir_recursive_absolute(root + "/repo/games")
	t.check(not Library.is_repo(root + "/repo"), "a folder without tools/versions.json isn't the repo")
	_write(root + "/repo/tools/versions.json", '{"godot": {"version": "9.9.9-stable"}}')
	t.check(Library.is_repo(root + "/repo"), "games/ plus tools/versions.json is the repo")
	t.check(Library.pinned_godot_version(root + "/repo") == "9.9.9-stable", "the pinned Godot version is read from versions.json")
	_write(root + "/repo/tools/versions.json", '{oops')
	t.check(Library.pinned_godot_version(root + "/repo") == "", "a broken versions.json gives no version instead of an error")
	_rmdir(root)
	# The real repo this launcher lives in, when run from source (npm run check does).
	var here := Library.detect_repo_dir()
	if here != "":
		t.check(Library.pinned_godot_version(here).begins_with("4."), "this repo pins a Godot 4 version")


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _rmdir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for dir in DirAccess.get_directories_at(path):
		_rmdir(path.path_join(dir))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
