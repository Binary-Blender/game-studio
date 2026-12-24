extends Node
## Fetches the catalog and downloads games, one at a time. This and the covers are the
## only things in Arcade that touch the network: plain GETs from the studio's public
## GitHub repo, with nothing about the player in them.

const Store := preload("res://store.gd")

signal catalog_changed
signal cover_ready
signal changed(id: String)                     # progress, or the queue moved
signal finished(id: String, problem: String)   # "" means installed
signal arcade_ready(setup_path: String)

const ARCADE := "arcade"
const STALL_SEC := 45.0

var library_dir := ""
var cache_dir := "user://store"
var catalog_url := Store.CATALOG_URL
var sources: Array = Store.SOURCES
var catalog := {"arcade": {}, "games": []}
var online := false       # the last check reached the catalog

var _queue: Array = []
var _job := {}            # the entry being fetched or unpacked
var _unpacking := false
var _http: HTTPRequest
var _thread: Thread
var _checking := false
var _seen_bytes := 0
var _quiet := 0.0
var _covers_busy := false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(cache_dir)
	# The last catalog we saw, so the shelf looks the same with no internet.
	var saved := Store.parse_catalog(FileAccess.get_file_as_string(_catalog_file()), sources) if FileAccess.file_exists(_catalog_file()) else {}
	if not saved.is_empty():
		catalog = saved


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


## Asks the repo what's new. True if it answered.
func check() -> bool:
	if _checking:
		return online
	_checking = true
	var http := HTTPRequest.new()
	http.timeout = 20.0
	http.body_size_limit = 2000000
	add_child(http)
	online = false
	if http.request(catalog_url) == OK:
		var reply: Array = await http.request_completed
		if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200:
			var text: String = reply[3].get_string_from_utf8()
			var fresh := Store.parse_catalog(text, sources)
			if not fresh.is_empty():
				online = true
				catalog = fresh
				_save(text)
	http.queue_free()
	_checking = false
	catalog_changed.emit()
	_fetch_covers()
	return online


func install(entry: Dictionary) -> void:
	if entry.is_empty() or is_busy(entry.id):
		return
	_queue.append(entry)
	changed.emit(entry.id)
	_next()


## Fetches the new Arcade's installer; arcade_ready says when it can be run.
func fetch_arcade() -> void:
	var entry: Dictionary = catalog.arcade.duplicate()
	if entry.is_empty():
		return
	entry["id"] = ARCADE
	entry["title"] = "Arcade"
	install(entry)


func is_busy(id: String) -> bool:
	return _job.get("id", "") == id or _queue.any(func(e): return e.id == id)


func is_unpacking(id: String) -> bool:
	return _unpacking and _job.get("id", "") == id


## 0..1 while downloading, -1 while waiting its turn.
func progress(id: String) -> float:
	if _job.get("id", "") != id:
		return -1.0
	if _unpacking:
		return 1.0
	return clampf(float(_http.get_downloaded_bytes()) / float(_job.size), 0.0, 1.0) if _http != null else 0.0


func cancel(id: String) -> void:
	_queue = _queue.filter(func(e): return e.id != id)
	if _job.get("id", "") == id and not _unpacking:
		_drop_request()
		_job = {}
		_next()
	changed.emit(id)


func _process(delta: float) -> void:
	if _http == null:
		return
	var bytes := _http.get_downloaded_bytes()
	if bytes != _seen_bytes:
		_seen_bytes = bytes
		_quiet = 0.0
		changed.emit(_job.id)
		return
	_quiet += delta
	if _quiet > STALL_SEC:
		_drop_request()
		_finish("The download stopped. Check the internet connection.")


func _next() -> void:
	if not _job.is_empty() or _queue.is_empty():
		return
	_job = _queue.pop_front()
	_unpacking = false
	var id: String = _job.id
	DirAccess.make_dir_recursive_absolute(library_dir)
	var free := DirAccess.open(cache_dir).get_space_left()
	if free > 0 and free < int(_job.size) + int(_job.unpacked) + 200000000:
		_finish.call_deferred("Not enough disk space for %s." % _job.title)
		return
	if FileAccess.file_exists(_file(_job)):
		_unpack()   # fetched before, but the game was open
		return
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_chunk_size = 1 << 20
	_http.body_size_limit = int(_job.size)
	_http.download_file = _file(_job) + ".part"
	add_child(_http)
	_seen_bytes = 0
	_quiet = 0.0
	_http.request_completed.connect(_on_downloaded)
	changed.emit(id)
	if _http.request(_job.url) != OK:
		_drop_request()
		_finish.call_deferred("Arcade couldn't start the download.")


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var part := _file(_job) + ".part"
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		DirAccess.remove_absolute(part)
		_finish("The download failed. Check the internet connection and try again.")
		return
	DirAccess.rename_absolute(part, _file(_job))
	_unpack()


## Checking and unpacking a few hundred MB takes seconds, so it runs off the main thread.
func _unpack() -> void:
	_unpacking = true
	changed.emit(_job.id)
	_thread = Thread.new()
	_thread.start(_unpack_work.bind(_job, _file(_job), library_dir))


func _unpack_work(job: Dictionary, path: String, library: String) -> void:
	var problem := ""
	var keep := false
	if not Store.verify(path, job.size, job.sha256):
		problem = "The download was damaged, so Arcade threw it away. Try again."
	elif job.id == ARCADE:
		keep = true
	else:
		problem = Store.install_zip(path, job, library)
		keep = problem.begins_with("Close ")   # good download, game open: use it next time
	if not keep:
		DirAccess.remove_absolute(path)
	_unpacked.call_deferred(problem)


func _unpacked(problem: String) -> void:
	_thread.wait_to_finish()
	_thread = null
	if problem == "" and _job.id == ARCADE:
		arcade_ready.emit(ProjectSettings.globalize_path(_file(_job)))
	_finish(problem)


func _finish(problem: String) -> void:
	var id: String = _job.id
	_job = {}
	_unpacking = false
	finished.emit(id, problem)
	changed.emit(id)
	_next()


func _drop_request() -> void:
	if _http == null:
		return
	_http.cancel_request()
	_http.queue_free()
	_http = null
	DirAccess.remove_absolute(_file(_job) + ".part")


func _fetch_covers() -> void:
	if _covers_busy:
		return
	_covers_busy = true
	var dir := covers_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	for entry: Dictionary in catalog.games.duplicate():
		var path := Store.cover_path(entry, dir)
		if entry.cover_url == "" or FileAccess.file_exists(path):
			continue
		var http := HTTPRequest.new()
		http.timeout = 20.0
		http.body_size_limit = 8000000
		add_child(http)
		if http.request(entry.cover_url) == OK:
			var reply: Array = await http.request_completed
			var image := Image.new()
			if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200 and image.load_png_from_buffer(reply[3]) == OK:
				if image.get_width() > 400:
					image.resize(400, int(400.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
				image.save_png(path)
				cover_ready.emit()
		http.queue_free()
	_covers_busy = false


## Removes installers, half downloads and packages nobody offers now; run once at start.
func tidy() -> void:
	var wanted: Array = catalog.games.map(func(entry): return _file(entry).get_file())
	for name in DirAccess.get_files_at(cache_dir):
		if name.ends_with(".part") or name.ends_with(".exe") or (name.ends_with(".zip") and not name in wanted):
			DirAccess.remove_absolute(cache_dir.path_join(name))


func covers_dir() -> String:
	return cache_dir.path_join("covers")


func _catalog_file() -> String:
	return cache_dir.path_join("catalog.json")


func _file(entry: Dictionary) -> String:
	return cache_dir.path_join("%s-%s.%s" % [entry.id, entry.version, "exe" if entry.id == ARCADE else "zip"])


func _save(text: String) -> void:
	var file := FileAccess.open(_catalog_file() + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	file.close()
	DirAccess.rename_absolute(_catalog_file() + ".tmp", _catalog_file())
