extends RefCounted
## The store without a network: reading the catalog, spotting updates, and putting a
## downloaded game in the library without ever losing the copy that works.

const Library := preload("res://library.gd")
const Store := preload("res://store.gd")
const ROOT := "user://test_store"
const URL := "https://github.com/Binary-Blender/game-studio/releases/download/alpha/v1.1.0/alpha.zip"

var _library := ""


func run(t) -> void:
	_library = ProjectSettings.globalize_path(ROOT).path_join("Library")
	Store._remove_dir(ROOT)
	DirAccess.make_dir_recursive_absolute(_library)
	_versions(t)
	_catalog(t)
	_merging(t)
	_installing(t)
	_refusing_bad_downloads(t)
	_repairing(t)
	Store._remove_dir(ROOT)
	t.check(not DirAccess.dir_exists_absolute(ROOT), "the test tidies up")


func _entry(extra := {}) -> Dictionary:
	var entry := {"id": "alpha", "title": "Alpha", "exe": "Alpha.exe", "version": "1.1.0",
		"url": URL, "sha256": "ab".repeat(32), "size": 1000, "unpacked": 5000}
	entry.merge(extra, true)
	return entry


func _read(games: Array, extra := {}) -> Dictionary:
	var data := {"format": 1, "games": games}
	data.merge(extra, true)
	return Store.parse_catalog(JSON.stringify(data))


func _versions(t) -> void:
	t.check(Store.is_newer("1.10.0", "1.9.9"), "1.10.0 is newer than 1.9.9 (numbers, not text)")
	t.check(not Store.is_newer("1.2.0", "1.2.0"), "the same version isn't an update")
	t.check(not Store.is_newer("1.1.9", "1.2.0"), "an older version is never an update")
	t.check(Store.is_newer("0.0.1", "rubbish"), "a broken installed version can be replaced")
	t.check(not Store.is_newer("rubbish", "1.0.0"), "a broken version in the catalog isn't an update")


func _catalog(t) -> void:
	var good := _read([_entry()])
	t.check(good.games.size() == 1 and good.games[0].size == 1000, "a good entry is read")
	t.check(good.arcade.is_empty(), "no arcade entry is fine")
	t.check(_read([], {"arcade": _entry()}).arcade.get("version", "") == "1.1.0", "the arcade entry is read")
	t.check(Store.parse_catalog("oops").is_empty(), "broken JSON isn't a catalog")
	t.check(_read([], {"format": 2}).is_empty(), "a newer format is left alone")
	for bad: Dictionary in [{"url": "https://example.com/alpha.zip"}, {"url": URL.replace("https", "http")},
			{"url": URL + "/../../x"}, {"sha256": "abc"}, {"sha256": "zz".repeat(32)}, {"size": 0},
			{"size": 3000000000}, {"version": "1.1"}, {"id": "../alpha"}]:
		t.check(_read([_entry(bad), _entry({"id": "beta"})]).games.size() == 1, "refused, without hiding the next game: %s" % bad)
	t.check(_read([_entry({"cover_url": "https://example.com/a.png"})]).games[0].cover_url == "", "a cover from elsewhere is ignored")


func _merging(t) -> void:
	var mine := [{"id": "alpha", "title": "Alpha", "version": "1.0.0", "install_dir": "x", "dev_dir": ""},
		{"id": "own", "title": "Own", "version": "1.0.0", "install_dir": "x", "dev_dir": ""}]
	var games := Store.merge(mine, _read([_entry(), _entry({"id": "beta", "title": "Beta"})]), "covers")
	t.check(games.map(func(g): return g.id) == ["alpha", "beta", "own"], "one card per game, sorted")
	t.check(Store.has_update(games[0]), "an installed older game has an update")
	t.check(games[1].install_dir == "" and not Store.has_update(games[1]), "a store game that isn't installed")
	t.check(games[2].store.is_empty() and not Store.has_update(games[2]), "a game that isn't in the store is left alone")
	mine[0].version = "2.0.0"
	t.check(not Store.has_update(Store.merge([mine[0]], _read([_entry()]), "")[0]), "a newer local build is never replaced")


func _installing(t) -> void:
	var zip := _zip({"alpha/Alpha.exe": "new exe", "alpha/game.json": JSON.stringify(_entry())})
	t.check(Store.install_zip(zip, _entry(), _library) == "", "a first install works")
	t.check(_text("alpha/Alpha.exe") == "new exe", "its exe is in the library")
	_write("alpha/Alpha.exe", "old exe")
	_write("alpha/leftover.txt", "from the old version")
	t.check(Store.install_zip(zip, _entry(), _library) == "", "an update works")
	t.check(_text("alpha/Alpha.exe") == "new exe" and not FileAccess.file_exists(_library + "/alpha/leftover.txt"), "the update replaces the whole folder")
	t.check(Store.folders(_library) == PackedStringArray(["alpha"]), "nothing else is left behind")
	var sha := FileAccess.get_sha256(zip)
	var size := FileAccess.get_file_as_bytes(zip).size()
	t.check(Store.verify(zip, size, sha), "a good download passes")
	t.check(not Store.verify(zip, size, "0".repeat(64)) and not Store.verify(zip, size + 1, sha), "a changed one doesn't")


func _refusing_bad_downloads(t) -> void:
	var manifest := JSON.stringify(_entry())
	for bad: Dictionary in [
			{"alpha/game.json": manifest},
			{"alpha/Alpha.exe": "x"},
			{"alpha/Alpha.exe": "x", "alpha/game.json": JSON.stringify(_entry({"version": "1.0.5"}))},
			{"alpha/Alpha.exe": "x", "alpha/game.json": manifest, "alpha/../../evil.txt": "x"},
			{"alpha/Alpha.exe": "x", "alpha/game.json": manifest, "beta/Beta.exe": "x"},
			{"alpha/Alpha.exe": "x", "alpha/game.json": manifest, "alpha/C:evil.txt": "x"}]:
		t.check(Store.install_zip(_zip(bad), _entry(), _library) != "", "refused: %s" % [bad.keys()])
		t.check(_text("alpha/Alpha.exe") == "new exe", "and the working copy is untouched")
	t.check(Store.folders(_library) == PackedStringArray(["alpha"]), "refused downloads leave nothing behind")


func _repairing(t) -> void:
	DirAccess.rename_absolute(_library + "/alpha", _library + "/.old-alpha")
	_write(".incoming-alpha/half.txt", "x")
	Store.repair(_library)
	t.check(_text("alpha/Alpha.exe") == "new exe", "a crash halfway through an update gives the old game back")
	_write(".old-alpha/Alpha.exe", "x")
	_write(".gone-beta/Beta.exe", "x")
	Store.repair(_library)
	t.check(Store.folders(_library) == PackedStringArray(["alpha"]), "leftovers are cleared")
	t.check(Store.uninstall("alpha", _library) and not DirAccess.dir_exists_absolute(_library + "/alpha"), "uninstalling removes the folder")
	t.check(not Store.uninstall("alpha", _library), "uninstalling twice says no")


func _zip(files: Dictionary) -> String:
	var path := ProjectSettings.globalize_path(ROOT).path_join("test.zip")
	var packer := ZIPPacker.new()
	packer.open(path)
	for name: String in files:
		packer.start_file(name)
		packer.write_file(files[name].to_utf8_buffer())
		packer.close_file()
	packer.close()
	return path


func _write(name: String, text: String) -> void:
	var path := _library.path_join(name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _text(name: String) -> String:
	return FileAccess.get_file_as_string(_library.path_join(name))
