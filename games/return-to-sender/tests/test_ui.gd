extends RefCounted
## Menus build and navigate, settings round-trip, the save menu lists slots,
## Audio plays known ids and ignores unknown ones, the pause menu works with
## the real battle rules and data, game over and credits build. Chapter 3:
## the pause menu fits four robots and their field abilities, the shop buys
## and sells, and the mall's sounds exist. Chapter 4: the orchard's sounds
## exist, the Courier's Log lists deliveries (open first, delivered stamped) and
## fits at both text sizes, key items can't be sold, and the HUD flashes red.

const UI := preload("res://scripts/ui/theme.gd")
const Settings := preload("res://scripts/ui/settings.gd")
const Title := preload("res://scripts/ui/title.gd")
const CourierLog := preload("res://scripts/ui/courier_log.gd")
const Hud := preload("res://scripts/world/hud.gd")


func run(t) -> void:
	var tree: SceneTree = t.get_tree()
	t.check(UI.build().default_font != null, "theme builds with a font")

	# Settings round-trip through the file, then restore.
	var before = Settings.value("music_volume")
	Settings.set_value("music_volume", 0.3)
	Settings.save_file()
	Settings.set_value("music_volume", 1.0)
	Settings.load_file()
	t.check(is_equal_approx(float(Settings.value("music_volume")), 0.3), "settings survive save and load")
	Settings.set_value("music_volume", before)
	Settings.save_file()
	t.check(Settings.value("text_size") in ["normal", "large"] and Settings.value("hold_to_skip") is bool, "accessibility settings exist")
	t.check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "Music and SFX buses exist")

	# Audio.
	Audio.sfx("no_such_sound")
	var playing: String = Audio.current_music()   # other tests may have started music
	Audio.music("no_such_track")
	t.check(Audio.current_music() == playing, "unknown music id is ignored")
	Audio.music("title", 0.0)
	t.check(Audio.current_music() == "title", "known music plays")
	var deck: AudioStreamPlayer = Audio._decks[Audio._active]
	t.check(deck.stream is AudioStreamWAV and deck.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "music loops")
	Audio.music("none", 0.0)
	t.check(Audio.current_music() == "", "music 'none' stops it")
	for id in ["confirm", "hit", "talk_blip", "thunder", "crash"]:
		t.check(Audio.has_sound(id), "sfx %s exists" % id)
	Audio.sfx("confirm")
	t.check(Audio._pool.any(func(p): return p.stream != null), "sfx plays from the pool")

	# Title: builds, focus starts on the menu, keyboard order runs down the list.
	var title: Control = load("res://scenes/ui/title.tscn").instantiate()
	t.add_child(title)
	await tree.process_frame
	await tree.process_frame
	t.check(title.menu_buttons.size() == 6, "title has six menu entries")
	var focus := title.get_viewport().gui_get_focus_owner()
	t.check(focus in title.menu_buttons, "a title menu button has focus")
	t.check(title.menu_buttons[0].find_next_valid_focus() in title.menu_buttons, "focus moves along the menu")
	title._open_settings()
	await tree.process_frame
	t.check(title.overlay != null and title.menu_buttons[0].focus_mode == Control.FOCUS_NONE, "settings overlay takes focus")
	title._close_overlay()
	t.check(title.overlay == null and title.menu_buttons[0].focus_mode == Control.FOCUS_ALL, "closing the overlay hands focus back")
	# With no saves: New Game has focus, Continue and Load can't take it.
	title.menu_buttons[1].disabled = true
	title.menu_buttons[2].disabled = true
	title._focus_menu()
	t.check(title.get_viewport().gui_get_focus_owner() == title.menu_buttons[0], "no saves: New Game has focus")
	t.check(title.menu_buttons[1].focus_mode == Control.FOCUS_NONE and title.menu_buttons[0].find_next_valid_focus() == title.menu_buttons[3], "no saves: the cursor skips Continue and Load")
	# Settings' controls page opens and backs out.
	title._open_settings()
	await tree.process_frame
	var panel = title.overlay.find_children("*", "PanelContainer", true, false)[0]
	panel.show_controls()
	t.check(panel.showing_controls(), "controls page opens")
	panel._hide_controls()
	t.check(not panel.showing_controls(), "controls page closes")
	title._close_overlay()

	# Save menu lists three slots and shows a real save.
	var saved_area := Game.area_id
	Game.area_id = "depot_yard"
	Game.party = ["stamp", "howie"]
	var had_slot := Game.has_save(3)
	if not had_slot:
		Game.save_game(3)
	var saves: Control = load("res://scenes/ui/save_menu.tscn").instantiate()
	saves.mode = "load"
	t.add_child(saves)
	await tree.process_frame
	t.check(saves.slot_buttons.size() == 3, "three save slots")
	t.check(saves.slot_lines(3)[0] != "Empty" and not saves.slot_buttons[2].disabled, "a filled slot shows its save")
	saves.queue_free()
	if not had_slot:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game._slot_path(3)))

	# Pause menu pauses, every tab builds, closing unpauses and emits closed.
	var pause: CanvasLayer = load("res://scenes/ui/pause_menu.tscn").instantiate()
	var closed := [false]
	pause.closed.connect(func(): closed[0] = true)
	t.add_child(pause)
	await tree.process_frame
	t.check(tree.paused, "pause menu pauses the game")
	for i in pause.TABS.size():
		pause.select_tab(i)
		t.check(pause.current_tab == i and pause._content.get_child_count() > 0, "tab %s builds" % pause.TABS[i])
	pause.close()
	t.check(not tree.paused and closed[0], "closing unpauses and emits closed")
	await tree.process_frame

	# Real data: the rules drive stats, equipping, chips and items.
	var keep := [Game.party, Game.robots, Game.items, Game.chips_installed, Game.progress, Game.charge, Game.area_id]
	Title.seed_demo_state()
	pause = load("res://scenes/ui/pause_menu.tscn").instantiate()
	t.add_child(pause)
	await tree.process_frame
	t.check(pause._rules != null and pause._has("equip"), "pause menu found the battle rules")
	var stats_before: int = pause._call("stat", ["stamp", "power"])
	t.check(pause._call("equip", ["stamp", "tool", "steel_knuckle"]) and Game.robots.stamp.parts.tool == "steel_knuckle", "equip a part")
	t.check(Game.count("magnet_hand") == 1, "the old part goes back to the bag")
	t.check(pause._call("stat", ["stamp", "power"]) != stats_before or DB.parts.steel_knuckle.get("bonus", {}).get("power", 0) == DB.parts.magnet_hand.get("bonus", {}).get("power", 0), "stats follow the part")
	t.check(not pause._call("equip", ["stamp", "sensor", "med_sensor"]), "Mercy-only part refused for Stamp")
	var used: int = pause._call("memory_used")
	t.check(pause._call("install_chip", ["chip_counter"]) and pause._call("memory_used") > used, "install a chip")
	var hp: int = pause._hp("stamp")
	t.check(pause._call("use_item_field", ["oil_can", "stamp"]) and pause._hp("stamp") > hp, "an oil can repairs Stamp")
	t.check(not pause._call("use_item_field", ["coolant", "stamp"]), "battle-only item refused outside battle")
	for i in pause.TABS.size():
		pause.select_tab(i)
		await tree.process_frame
		t.check(pause._content.get_child_count() > 0, "real-data tab %s builds" % pause.TABS[i])
	pause.select_tab(0)
	await tree.process_frame
	t.check(pause._content.find_children("*", "GridContainer", true, false)[0].get_child_count() >= 6, "party cards list stats")
	pause.close()
	Game.party = keep[0]; Game.robots = keep[1]; Game.items = keep[2]; Game.chips_installed = keep[3]
	Game.progress = keep[4]; Game.charge = keep[5]; Game.area_id = keep[6]

	# Chapter 3: four robots (Pick's data is made up until battle adds it), shop, new sounds.
	keep = [Game.party, Game.robots, Game.items, Game.chips_installed, Game.progress, Game.charge, Game.area_id, Game.scrap]
	var party_data: Dictionary = DB.party.duplicate(true)
	await _chapter3(t, tree)
	DB.party = party_data
	Game.party = keep[0]; Game.robots = keep[1]; Game.items = keep[2]; Game.chips_installed = keep[3]
	Game.progress = keep[4]; Game.charge = keep[5]; Game.area_id = keep[6]; Game.scrap = keep[7]

	# Chapter 4: sounds, the Courier's Log, key items in the shop, the damage flash.
	keep = [Game.party, Game.robots, Game.items, Game.chips_installed, Game.progress, Game.charge, Game.area_id, Game.scrap, Game.flags]
	party_data = DB.party.duplicate(true)
	await _chapter4(t, tree)
	CourierLog.fixture = null
	DB.party = party_data
	Game.party = keep[0]; Game.robots = keep[1]; Game.items = keep[2]; Game.chips_installed = keep[3]
	Game.progress = keep[4]; Game.charge = keep[5]; Game.area_id = keep[6]; Game.scrap = keep[7]; Game.flags = keep[8]

	# Game over and credits build (their buttons change scene, so they aren't pressed here).
	var over: Control = load("res://scenes/ui/game_over.tscn").instantiate()
	t.add_child(over)
	await tree.process_frame
	t.check(over.buttons.size() == 2 and over.get_viewport().gui_get_focus_owner() == over.buttons[0], "game over offers retry, focused")
	over.queue_free()
	var credits: Control = load("res://scenes/ui/credits.tscn").instantiate()
	t.add_child(credits)
	await tree.process_frame
	t.check(credits.roll.get_child_count() > 15, "credits roll has content")
	credits.set_process(false)
	credits.set_process_unhandled_input(false)
	credits.queue_free()
	title.queue_free()
	Game.area_id = saved_area
	await tree.process_frame


func _chapter3(t, tree: SceneTree) -> void:
	const Settings := preload("res://scripts/ui/settings.gd")
	Title.seed_chapter3_demo()
	t.check(Game.party.size() == 4 and UI.field_abilities("howie") == ["smash", "wade"] and UI.field_abilities("pick") == ["dig"], "field abilities read a string or a list")
	var text_size = Settings.value("text_size")
	for size in ["normal", "large"]:
		Settings.set_value("text_size", size)
		var pause: CanvasLayer = load("res://scenes/ui/pause_menu.tscn").instantiate()
		t.add_child(pause)
		await tree.process_frame
		await tree.process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
		var cards: Array = pause._content.find_children("*", "PanelContainer", true, false).filter(func(c): return c.custom_minimum_size.x >= 240)
		t.check(cards.size() == 4, "party tab shows four robots (%s text)" % size)
		var inside: bool = cards.all(func(c): return screen.encloses(c.get_global_rect()) and pause._content.get_global_rect().grow(4).encloses(c.get_global_rect()))
		t.check(inside, "four party cards fit inside the menu at 1280x720 (%s text)" % size)
		var tags: Array = pause._content.find_children("*", "Label", true, false).map(func(l): return l.text)
		t.check("WADE" in tags and "SMASH" in tags and "DIG" in tags and "SCAN" in tags, "party cards show field abilities (%s text)" % size)
		pause.select_tab(pause.TABS.find("PARTS"))
		await tree.process_frame
		await tree.process_frame
		var names: Array = pause._content.find_children("*", "Button", true, false).filter(func(b): return b.text == "PICK" or b.text == "Pick")
		t.check(names.size() == 1 and screen.encloses(names[0].get_global_rect()), "parts tab offers all four robots (%s text)" % size)
		pause.close()
		await tree.process_frame
	Settings.set_value("text_size", text_size)

	# The shop, through the fallback path (no buy/sell in rules.gd yet, or forced off).
	var shop: CanvasLayer = load("res://scenes/ui/shop.tscn").instantiate()
	shop.shop_id = "test_counter"
	shop.shop_data = {"name": "Test Counter", "greeting": "Welcome, Valued Customer!", "stock": ["oil_can", "mega_oil", "steel_knuckle", "no_such_thing"]}
	var shut := [false]
	shop.closed.connect(func(): shut[0] = true)
	t.add_child(shop)
	await tree.process_frame
	await tree.process_frame
	t.check(tree.paused, "shop pauses the game")
	t.check(shop.list_buttons.size() == 3, "shop lists its stock and skips unknown ids")
	t.check(shop.get_viewport().gui_get_focus_owner() == shop.list_buttons[0], "the first item has focus")
	shop._rules = null
	var price: int = shop.buy_price("oil_can")
	t.check(price == int(DB.items.oil_can.price) and shop.sell_price("oil_can") == price / 2, "fallback prices: the price field, half to sell")
	Game.scrap = 100
	var had := Game.count("oil_can")
	t.check(shop.buy("oil_can", 2) == 2 and Game.count("oil_can") == had + 2 and Game.scrap == 100 - 2 * price, "buy two oil cans")
	Game.scrap = price - 1
	t.check(shop.buy("oil_can") == 0 and Game.scrap == price - 1, "can't buy without the Scrap")
	Game.scrap = 0
	t.check(shop.sell("oil_can") == 1 and Game.scrap == price / 2 and Game.count("oil_can") == had + 1, "sell one back for half")
	Game.items["chip_counter"] = 1
	Game.chips_installed = ["chip_counter"]
	t.check(shop.sellable_count("chip_counter") == 0 and shop.sell("chip_counter") == 0, "an installed chip stays")
	# Through the screen: a cheap buy rings straight up, an expensive one asks first.
	Game.scrap = 500
	shop.list_buttons[0].grab_focus()
	shop.change_qty(1)
	t.check(shop.qty == 2, "right adds one more")
	had = Game.count("oil_can")
	shop._on_row_pressed("oil_can")
	t.check(Game.count("oil_can") == had + 2 and Game.scrap == 500 - 2 * price, "pressing an item buys the quantity")
	shop._on_row_pressed("steel_knuckle")
	t.check(shop._confirming, "an expensive part asks first")
	t.check(Game.scrap == 500 - 2 * price, "nothing spent before the answer")
	shop.cancel_confirm()
	t.check(not shop._confirming, "the question can be backed out of")
	shop.set_mode("sell")
	await tree.process_frame
	t.check(shop.list_buttons.size() == shop.listed().size() and shop.list_buttons.size() > 3, "sell tab lists the bag")
	shop.close()
	t.check(not tree.paused and shut[0], "leaving the shop unpauses and emits closed")
	await tree.process_frame

	for id in ["mall", "mall_tunnels", "customer_boss", "shop"]:
		t.check(Audio._music_paths.has(id) and ResourceLoader.exists(Audio._music_paths[id]), "music %s exists" % id)
	for id in ["chime", "splash", "wade", "dig", "register", "pa_static", "coin"]:
		t.check(Audio._sfx_paths.has(id) and ResourceLoader.exists(Audio._sfx_paths[id]), "sfx %s exists" % id)


func _chapter4(t, tree: SceneTree) -> void:
	const Settings := preload("res://scripts/ui/settings.gd")
	for id in ["orchard", "trenches", "fire_control_boss", "widow", "ceasefire"]:
		t.check(Audio._music_paths.has(id) and ResourceLoader.exists(Audio._music_paths[id]), "music %s exists" % id)
	for id in ["mine_blast", "shell_whistle", "apple", "radio", "crow", "whistle"]:
		t.check(Audio._sfx_paths.has(id) and ResourceLoader.exists(Audio._sfx_paths[id]), "sfx %s exists" % id)
	Audio.music("orchard", 0.0)
	var deck: AudioStreamPlayer = Audio._decks[Audio._active]
	t.check(Audio.current_music() == "orchard" and deck.stream is AudioStreamWAV and deck.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the orchard theme plays and loops")
	Audio.music("none", 0.0)

	# The log's data: story's file if it's there (each entry has a title), else nothing.
	CourierLog.fixture = null
	if FileAccess.file_exists(CourierLog.PATH):
		var real: Dictionary = CourierLog.data()
		t.check(not real.is_empty() and real.values().all(func(e): return e is Dictionary and e.has("title")), "deliveries.json parses, every delivery has a title")
	else:
		t.check(CourierLog.data().is_empty() and CourierLog.listed().is_empty(), "no deliveries.json: an empty log, no errors")
	CourierLog.fixture = {"_comment": "skipped", "broken": 5, "ok": {"title": "Fine", "start_flag": "", "done_flag": "never_set_flag"}}
	t.check(CourierLog.data().keys() == ["ok"], "malformed log entries are skipped")
	t.check(CourierLog.listed().size() == 1 and not CourierLog.listed()[0].done, "an entry with no start flag is open from the start")

	# The stand-in log: open ones first, delivered after, unstarted hidden.
	Title.seed_chapter3_demo()
	Game.flags = {}
	CourierLog.fixture = CourierLog.demo_data()
	CourierLog.seed_demo_flags()
	var order: Array = CourierLog.listed().map(func(e): return e.id)
	t.check(order == ["the_parcel", "sealed_orders", "white_flag", "bushels_letter", "mops_note"], "log: open first, then delivered, unstarted hidden (%s)" % [order])
	Game.flags.erase("demo_note_done")
	order = CourierLog.listed().map(func(e): return e.id)
	t.check(order.find("mops_note") < order.find("bushels_letter"), "clearing a done flag reopens a delivery")
	CourierLog.seed_demo_flags()

	# A key item in the satchel (made up here, so this works before battle adds them).
	DB.items["test_key_letter"] = {"name": "Test Letter", "description": "Somebody's post.", "price": 0, "key": true}
	Game.items["test_key_letter"] = 1
	t.check(CourierLog.carried() == ["test_key_letter"] or "test_key_letter" in CourierLog.carried(), "the log knows what's in the satchel")

	var text_size = Settings.value("text_size")
	for size in ["normal", "large"]:
		Settings.set_value("text_size", size)
		var pause: CanvasLayer = load("res://scenes/ui/pause_menu.tscn").instantiate()
		t.add_child(pause)
		await tree.process_frame
		var log_tab: int = pause.TABS.find("LOG")
		t.check(log_tab >= 0, "the pause menu has a LOG tab")
		pause.tab_buttons[log_tab].grab_focus()
		await tree.process_frame
		await tree.process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
		var last_tab: Button = pause.tab_buttons[pause.tab_buttons.size() - 1]
		t.check(screen.encloses(last_tab.get_global_rect()), "all eight tabs fit across (%s text)" % size)
		var page: Control = pause._content.get_child(pause._content.get_child_count() - 1)
		var rows: Array = page.rows
		t.check(rows.size() == 5, "log lists five deliveries (%s text)" % size)
		var box: Rect2 = pause._content.get_global_rect().grow(4)
		var detail: Control = page._detail
		var first_row: Control = rows[0]
		# Headless windows aren't always 720 tall, so: the content area the menu would
		# have at 720 must hold the page's minimum size, and nothing spills sideways.
		var view: Vector2 = pause.get_viewport().get_visible_rect().size
		var room_at_720: float = pause._content.size.y - (view.y - 720.0) - 2 * 26
		var need: Vector2 = page.get_combined_minimum_size()
		t.check(need.y <= room_at_720 and need.x <= pause._content.size.x - 2 * 26 and box.encloses(first_row.get_global_rect()) and box.encloses(detail.get_global_rect()) and box.end.x <= 1280,
			"log fits inside the menu at 1280x720 (%s text): needs %s, room %.0f high" % [size, need, room_at_720])
		var labels: Array = first_row.find_children("*", "Label", true, false)
		t.check(labels.all(func(l): return l.get_global_rect().end.x <= first_row.get_global_rect().end.x + 1), "row text stays inside its row (%s text)" % size)
		# Keyboard and pad: Enter/A on the tab drops into the list; focus walks down it.
		pause._focus_content()
		t.check(pause.get_viewport().gui_get_focus_owner() == rows[0], "confirming the LOG tab focuses the first delivery")
		var next_row: Control = rows[0].find_next_valid_focus()
		t.check(next_row == rows[1], "focus moves down the list")
		t.check(not page._stamp.visible, "an open delivery has no stamp")
		var done_row: Button = rows[3]
		done_row.grab_focus()
		await tree.process_frame
		var shown: Array = page._detail.find_children("*", "Label", true, false).map(func(l): return l.text)
		t.check("BUSHEL'S APPLE COUNT" in shown and page._stamp.visible, "a delivered one shows its waybill, stamped DELIVERED (%s text)" % size)
		t.check(box.encloses(detail.get_global_rect()), "the stamped waybill fits too (%s text)" % size)
		var marks: Array = done_row.find_children("*", "Control", true, false).filter(func(c): return c.has_method("needed_size"))
		t.check(marks.size() == 1, "delivered rows carry a small stamp")
		var all_text: Array = page.find_children("*", "Label", true, false).map(func(l): return l.text)
		t.check(all_text.any(func(s): return "Test Letter" in s), "the log shows what's in the satchel")
		pause.close()
		await tree.process_frame
	Settings.set_value("text_size", text_size)

	# An empty log still builds.
	CourierLog.fixture = {}
	var empty: Control = CourierLog.new()
	t.add_child(empty)
	t.check(empty.rows.is_empty() and not empty._detail.visible, "an empty log builds with no rows")
	empty.queue_free()

	# Key items stay out of the shop's sell list and can't be sold.
	var shop: CanvasLayer = load("res://scenes/ui/shop.tscn").instantiate()
	shop.shop_id = "test_counter"
	shop.shop_data = {"name": "Test Counter", "greeting": "Apples?", "stock": ["oil_can"]}
	t.add_child(shop)
	await tree.process_frame
	shop._rules = null
	shop.set_mode("sell")
	await tree.process_frame
	t.check(not "test_key_letter" in shop.listed() and shop.list_buttons.size() == shop.listed().size(), "key items aren't on the sell list")
	t.check(shop.sellable_count("test_key_letter") == 0 and shop.sell("test_key_letter") == 0 and Game.count("test_key_letter") == 1, "key items can't be sold")
	shop.close()
	await tree.process_frame
	DB.items.erase("test_key_letter")
	Game.items.erase("test_key_letter")

	# The HUD's red damage flash (world calls hud.flash_damage() on a mine or shell).
	var hud: CanvasLayer = Hud.new()
	t.add_child(hud)
	await tree.process_frame
	t.check(hud.has_method("flash_damage"), "the HUD has flash_damage()")
	hud.flash_damage()
	hud.flash_damage(0.6)
	var flashes: Array = hud.find_children("DamageFlash", "", false, false)
	t.check(flashes.size() == 1 and flashes[0].is_showing(), "flash_damage shows one red overlay")
	var overlay: Control = flashes[0]
	t.check(overlay.get_index() < hud._fade.get_index(), "the red flash sits under the fade to black")
	await tree.create_timer(1.0).timeout
	t.check(not overlay.is_showing(), "the red flash fades away")
	hud.queue_free()
	await tree.process_frame
