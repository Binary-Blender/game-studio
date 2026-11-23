extends RefCounted
## The walkthrough (stack/07): the bot, playing like a sensible player, opens every region
## without going bankrupt, on several seeds (breakdowns and the market's noise differ),
## and in a sensible time. And the other side of the money pressure: a railroad that
## borrows to the hilt and builds track it never runs trains on goes bankrupt.

const World := preload("res://scripts/rail/world.gd")
const Bot := preload("res://scripts/rail/bot.gd")
const DB := preload("res://scripts/db.gd")
const SEEDS := [1, 2, 3, 17, 42]
## The first region should open within this many quarters for a sensible player.
const FIRST_REGION_BY := 8


func run(t) -> void:
	var regions: int = DB.map().regions.size()
	for seed_value: int in SEEDS:
		var world := World.new()
		world.setup(DB.map(), DB.rules(), seed_value)
		var bot := Bot.new()
		var opened_at := {}
		while world.history.size() < 16 and world.state == "playing":
			bot.act(world, World.TICK)
			world.update(World.TICK)
			if not opened_at.has(world.unlocked):
				opened_at[world.unlocked] = world.history.size()
		t.check(world.state == "playing", "seed %d: the bot never goes bankrupt (16 quarters)" % seed_value)
		t.check(world.unlocked == regions, "seed %d: the bot opens every region (%d of %d)" % [seed_value, world.unlocked, regions])
		t.check(int(opened_at.get(2, 99)) <= FIRST_REGION_BY, "seed %d: the second region opens by quarter %d (took %d)" % [seed_value, FIRST_REGION_BY, int(opened_at.get(2, 99))])
		t.check(int(opened_at.get(2, 0)) >= 3, "seed %d: but not straight away (took %d quarters)" % [seed_value, int(opened_at.get(2, 0))])
		t.check(world.fortune() > float(DB.rules().start.player_shares) * float(DB.rules().start.price), "seed %d: the bot's fortune grows" % seed_value)

	# Reckless: borrow everything, build every line it can, never buy a train.
	var reckless := World.new()
	reckless.setup(DB.map(), DB.rules(), 1)
	while reckless.sell_bond() == "sold":
		pass
	for a in reckless.cities.size():
		for b in range(a + 1, reckless.cities.size()):
			reckless.build_line(a, b)
	var quarters := 0
	while reckless.state == "playing" and quarters < 12:
		reckless.update(float(DB.rules().quarter_seconds))
		quarters = reckless.history.size()
	t.check(reckless.state == "bankrupt", "a railroad of track with no trains goes bankrupt (after %d quarters)" % quarters)
