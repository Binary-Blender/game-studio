extends RefCounted
## The screens, played with the mouse: the title, Begin, and the whole 0.1 walkthrough
## through the play screen's own click handlers (links in the page, verb menus, the
## compass, the moment buttons, the carried things, the map), ending at the end card.
## Then Continue, Begin again's question, the cards, Esc, and the demo arguments.

const Walkthrough := preload("res://scripts/story/walkthrough.gd")
const Game := preload("res://scripts/game.gd")
const Title := preload("res://scripts/ui/title.gd")
const MapView := preload("res://scripts/ui/map_view.gd")


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var saved_path: String = saves.path
	saves.path = "user://test_saves/main_story.json"
	_clear(saves)
	saves.load_story()

	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main.screen is Title, "the game opens on the title")
	var title: Title = main.screen
	t.check(not title.buttons["continue"].visible and title.buttons.begin.text == "Begin", "with no story yet there's no Continue")
	title.buttons.begin.pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen is Game, "Begin starts the story")
	var game: Game = main.screen
	t.check(game.page.text.contains("hospice") and game.page.text.contains("[url=t:nameplate]"), "the page opens with the intro and the gate, its words linked")
	t.check(game.pic.texture != null, "the gate's picture shows")
	t.check(not game.layer_buttons.then.visible and not game.drift_meter.visible, "before you can dive, no moment buttons or drift meter")
	t.check(game.compass.north.visible and not game.compass.west.visible, "the compass shows only the ways there are")

	for i in Walkthrough.STEPS.size():
		var ok := await _click(t, game, Walkthrough.STEPS[i])
		t.check(ok, "walkthrough step %d (%s) can be clicked" % [i + 1, JSON.stringify(Walkthrough.STEPS[i])])
		if i == 2:
			t.check(game.layer_buttons.then.visible and game.drift_meter.visible and game.quill_button.visible, "after the clock: the Now and Then buttons, the drift meter, Ask Quill")
		if i == 6:
			t.check(game._image == "conservatory_then" and game.layer_buttons.then.button_pressed, "diving changes the picture, and Then is lit")
			t.check(game.page.text.contains("[url=t:radio]") and not game.page.text.contains("[url=t:moths]"), "only what's here and now is linked; older text is dimmed")
		if i == 12:
			t.check(saves.story.reclaimed == ["photo"], "the story is saved after every action")
	t.check(game.world.ended == "act1", "the walkthrough reaches the end of part one by clicks alone")
	t.check(game.overlay != null and game.overlay.find_children("*", "Button", true, false).size() == 1, "the end card shows, with its one button")
	t.check(not saves.has_story(), "a finished story isn't offered to Continue")

	# Continue, and Begin again's question.
	var w = game.world
	w.ended = ""
	saves.save_story(w.to_dict())
	main.show_title()
	await t.get_tree().process_frame
	title = main.screen
	t.check(title.buttons["continue"].visible and title.buttons.begin.text == "Begin again", "with a story saved, Continue shows")
	title.buttons.begin.pressed.emit()
	t.check(title.confirm != null and main.screen == title, "Begin again asks first")
	var esc := InputEventAction.new()
	esc.action = "back"
	esc.pressed = true
	main._unhandled_input(esc)
	t.check(title.confirm == null, "Esc keeps the story")
	title.buttons["continue"].pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	t.check(game is Game and game.world.room == "study" and game.world.reclaimed.size() == 2, "Continue picks up where you were")

	# The cards, and Esc.
	game.show_journal()
	t.check(game.overlay != null and _text(game.overlay).contains("Memories reclaimed: 2 of 2") and _text(game.overlay).contains("Ottilie’s inventory"), "the journal shows what you've learned and reclaimed")
	main._unhandled_input(esc)
	t.check(game.overlay == null, "Esc closes a card")
	main._unhandled_input(esc)
	t.check(game.overlay != null and _text(game.overlay).contains("Paused"), "Esc opens the menu")
	main._unhandled_input(esc)
	game.show_map()
	var view: MapView = _map_view(game)
	t.check(view != null, "the map opens")
	if view != null:
		view.size = view.custom_minimum_size
		view.layout_boxes()
		t.check(view.room_at(view.boxes.kitchen.get_center()) == "kitchen" and view.room_at(Vector2(-5, -5)) == "", "the map knows which room is under a click")
	# Holding a thing: a right-click puts it down.
	game.close_overlay()
	game.set_holding("lamp")
	t.check(game.status.text.contains("Using the salvager’s lamp"), "the status line says what you're holding")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	game._gui_input(right)
	t.check(game.holding == "", "a right-click stops using it")
	main.queue_free()
	await t.get_tree().process_frame

	# Demo arguments.
	var args: Dictionary = load("res://scripts/main.gd").parse_args(PackedStringArray(["--demo-steps=4", "--demo-screen=map", "--other"]))
	t.check(args == {"steps": "4", "screen": "map"}, "demo arguments parse; others are ignored")
	_clear(saves)
	saves.path = saved_path
	saves.load_story()


## Does one walkthrough action the way a player would, through the screen. False if the
## click it needs isn't there.
func _click(t, game: Game, action: Dictionary) -> bool:
	var before: int = game.world.log.size()
	match str(action.do):
		"go":
			var b: Button = game.compass[action.dir]
			if not b.visible:
				return false
			b.pressed.emit()
		"shift":
			var b: Button = game.layer_buttons[action.layer]
			if not b.visible:
				return false
			b.pressed.emit()
		"travel":
			game.show_map()
			var view: MapView = _map_view(game)
			if view == null:
				return false
			view.size = view.custom_minimum_size
			view.layout_boxes()
			if not view.boxes.has(action.room) or view.room_at(view.boxes[action.room].get_center()) != action.room:
				return false
			view.room_clicked.emit(action.room)
		"verb":
			if not _open(game, str(action.id)):
				return false
			if game.world.log.size() == before:   # a menu opened: choose the verb
				var i: int = game.menu_verbs.find(action.verb)
				if i < 0 or game.menu_target != action.id:
					return false
				game.choose_verb(i)
		"use":
			if not _open(game, str(action.item)):
				return false
			var i: int = game.menu_verbs.find("use")
			if i < 0:
				return false
			game.choose_verb(i)
			if game.holding != action.item:
				return false
			if game.page.text.contains("[url=t:%s]" % action.id):
				game.click_link("t:" + str(action.id))
			elif game.world.inventory.has(action.id):
				game.click_item(str(action.id))
			else:
				return false
	await t.get_tree().process_frame
	return game.world.log.size() == before + 1


## Clicks a thing: its link in the live page, or its button among the carried things.
func _open(game: Game, id: String) -> bool:
	if game.world.inventory.has(id):
		for b: Node in game.carry_box.get_children():
			if b.get_meta("item", "") == id and not b.is_queued_for_deletion():
				game.click_item(id)
				return true
		return false
	if not _live_text(game).contains("[url=t:%s]" % id):
		return false
	game.click_link("t:" + id)
	return true


func _map_view(game: Game) -> MapView:
	if game.overlay == null:
		return null
	for n: Node in game.overlay.find_children("*", "", true, false):
		if n is MapView:
			return n
	return null


## The page's text from the newest entries (the live ones).
func _live_text(game: Game) -> String:
	return game.page.text


func _text(node: Node) -> String:
	var out := ""
	for l: Node in node.find_children("*", "", true, false):
		if l is Label:
			out += l.text + "\n"
		elif l is RichTextLabel:
			out += l.text + "\n"
	return out


func _clear(saves: Node) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.path + suffix))
