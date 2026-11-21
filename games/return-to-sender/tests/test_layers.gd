extends RefCounted
## Screen layering: what's being said must sit above the HUD's fade-to-black
## (the opening plays its first lines over black), and the pause menu above both.


func run(t) -> void:
	var hud: CanvasLayer = load("res://scripts/world/hud.gd").new()
	var box: CanvasLayer = load("res://scripts/world/dialogue_box.gd").new()
	t.add_child(hud)
	t.add_child(box)
	await t.get_tree().process_frame
	t.check(box.layer > hud.layer, "dialogue (%d) draws above the HUD fade (%d)" % [box.layer, hud.layer])
	t.check(box.layer < 50, "dialogue stays below the pause menu (50)")
	hud.queue_free()
	box.queue_free()
	await t.get_tree().process_frame
