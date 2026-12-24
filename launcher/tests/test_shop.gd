extends RefCounted
## Downloads, against a tiny web server on this PC: a good one installs, and anything
## wrong leaves the library as it was and says so.

const Shop := preload("res://shop.gd")
const Store := preload("res://store.gd")
const ROOT := "user://test_shop"

var _server := TCPServer.new()
var _files := {}         # path -> bytes
var _clients := []
var _serving := true
var _results := []


func run(t) -> void:
	Store._remove_dir(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT)
	t.check(_server.listen(0, "127.0.0.1") == OK, "the test server starts")
	var base := "http://127.0.0.1:%d/" % _server.get_local_port()
	_serve(t)

	var good := _zip("alpha", "1.0.0")
	var hurt := good.duplicate()
	hurt[hurt.size() / 2] ^= 255
	_files = {"/alpha.zip": good, "/hurt.zip": hurt}
	var entries := [_entry("alpha", good, base + "alpha.zip"), _entry("hurt", good, base + "hurt.zip"), _entry("lost", good, base + "lost.zip")]
	_files["/catalog.json"] = JSON.stringify({"format": 1, "games": entries,
		"arcade": _entry("arcade", good, base + "alpha.zip")}).to_utf8_buffer()

	var shop := _shop(t, base)
	t.check(await shop.check() and shop.catalog.games.size() == 3, "the catalog arrives")
	var library: String = shop.library_dir
	for entry: Dictionary in shop.catalog.games:
		shop.install(entry)
	t.check(shop.is_busy("alpha") and shop.is_busy("lost") and shop.progress("lost") == -1.0, "one downloads while the others wait")
	await _until(t, func(): return _results.size() == 3)
	t.check(_results.size() == 3, "every download finishes one way or the other")
	if _results.size() == 3:
		t.check(_results[0] == ["alpha", ""], "the good one installs (%s)" % [_results[0]])
		t.check("damaged" in _results[1][1], "a damaged one is thrown away (%s)" % [_results[1]])
		t.check("failed" in _results[2][1], "a missing one fails (%s)" % [_results[2]])
	t.check(Store.folders(library) == PackedStringArray(["alpha"]), "only the good one is in the library")
	t.check(DirAccess.get_files_at(shop.cache_dir) == PackedStringArray(["catalog.json"]), "no downloads are left lying about")

	shop.install(shop.catalog.games[0])
	shop.cancel("alpha")
	t.check(not shop.is_busy("alpha"), "a download can be cancelled")

	# Arcade's own update is fetched and checked, but only run when the player says so.
	var setups := []
	shop.arcade_ready.connect(func(path): setups.append(path))
	shop.fetch_arcade()
	await _until(t, func(): return not setups.is_empty())
	t.check(setups.size() == 1 and FileAccess.get_file_as_bytes(setups[0]) == good, "Arcade's new installer arrives whole")
	shop.tidy()
	t.check(DirAccess.get_files_at(shop.cache_dir) == PackedStringArray(["catalog.json"]), "and is cleared away at the next start")
	shop.queue_free()

	# No internet: the last catalog is still there, and asking again says no.
	_serving = false
	await t.get_tree().create_timer(0.1).timeout
	_server.stop()
	var later := _shop(t, base)
	t.check(later.catalog.games.size() == 3, "the shelf is remembered with no internet")
	t.check(not await later.check() and later.catalog.games.size() == 3, "a failed check keeps it")
	later.queue_free()
	await t.get_tree().process_frame
	Store._remove_dir(ROOT)


func _shop(t, base: String) -> Shop:
	var shop := Shop.new()
	shop.cache_dir = ROOT + "/store"
	shop.library_dir = ProjectSettings.globalize_path(ROOT + "/Library")
	shop.catalog_url = base + "catalog.json"
	shop.sources = [base]
	t.add_child(shop)
	shop.finished.connect(func(id, problem): _results.append([id, problem]))
	return shop


func _entry(id: String, bytes: PackedByteArray, url: String) -> Dictionary:
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(bytes)
	return {"id": id, "title": id.capitalize(), "exe": "Game.exe", "version": "1.0.0", "url": url,
		"sha256": sha.finish().hex_encode(), "size": bytes.size(), "unpacked": bytes.size()}


func _zip(id: String, version: String) -> PackedByteArray:
	var path := ROOT + "/made.zip"
	var packer := ZIPPacker.new()
	packer.open(path)
	packer.start_file(id + "/Game.exe")
	packer.write_file("pretend exe".to_utf8_buffer())
	packer.close_file()
	packer.start_file(id + "/game.json")
	packer.write_file(JSON.stringify({"id": id, "title": id.capitalize(), "exe": "Game.exe", "version": version}).to_utf8_buffer())
	packer.close_file()
	packer.close()
	var bytes := FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	return bytes


func _until(t, done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await t.get_tree().create_timer(0.05).timeout


func _serve(t) -> void:
	while _serving:
		while _server.is_connection_available():
			_clients.append(_server.take_connection())
		for client: StreamPeerTCP in _clients.duplicate():
			client.poll()
			if client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				_clients.erase(client)
			elif client.get_available_bytes() > 0:
				var path := client.get_utf8_string(client.get_available_bytes()).get_slice(" ", 1)
				var body: PackedByteArray = _files.get(path, PackedByteArray())
				var status := "200 OK" if _files.has(path) else "404 Not Found"
				client.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [status, body.size()]).to_utf8_buffer())
				client.put_data(body)
				_clients.erase(client)
		await t.get_tree().process_frame
