extends SceneTree
## Plays one mission, the walkthrough bot (0.35, or the caution given) against the enemy AI (0.6), printing the board
## (upper case: yours; a digit: hit points; ': a neutral building) after every turn.
##   godot --headless --path . -s res://data/maps/src/watch.gd -- m03 [rounds] [map id] [commander] [bot caution]
## The enemy plays at the mission's rank (its own `enemy_rank`, else its act's), as in the campaign.
const Battle := preload("res://scripts/rules/battle.gd")
const AI := preload("res://scripts/rules/ai.gd")
const DB := preload("res://scripts/db.gd")
const L := {"commander": "c", "scavenger": "s", "scout": "o", "brawler": "b", "artillery": "a", "lancer": "l", "flyer": "y", "mender": "m", "siege": "w"}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var upto := int(args[1]) if args.size() > 1 else 40
	var test = load("res://tests/test_campaign.gd").new()
	var map := DB.map(args[2] if args.size() > 2 else id)
	var act := DB.act_index(id)
	var rank := int(DB.campaign().acts[act].get("enemy_rank", 1)) if act >= 0 else 1
	rank = int(DB.mission(id).get("enemy_rank", rank))
	var b: Battle = test._start(map, args[3] if args.size() > 3 else "vell", id, rank)
	var bot := AI.new()
	bot.caution = float(args[4]) if args.size() > 4 else 0.35
	var enemy := AI.new()
	var seen := 0
	while b.state == "playing" and b.round_number <= upto:
		var owner := b.side
		var ai := bot if owner == 0 else enemy
		while b.state == "playing" and b.side == owner:
			AI.apply(b, ai.next_action(b))
		while seen < b.events.size():
			var e: Dictionary = b.events[seen]
			seen += 1
			if str(e.kind) in ["built", "destroyed", "captured", "ability", "over"]:
				print("  ", e)
		_show(b, owner)
	print("result: winner %d %s round %d lost %s" % [b.winner, b.reason, b.round_number, b.lost])
	quit()

func _show(b: Battle, owner: int) -> void:
	print("round %d after side %d; scrap %s" % [b.round_number, owner, b.scrap])
	for y in b.height:
		var row := ""
		for x in b.width:
			var c := Vector2i(x, y)
			var i := b.unit_at(c)
			if i >= 0:
				var u: Dictionary = b.units[i]
				var l: String = L[str(u.type)]
				row += (l.to_upper() if int(u.side) == 0 else l) + str(mini(9, int(u.hp)))
			else:
				var t := b.tile(c)
				var bi := b.building_at(c)
				var mark := " "
				if bi >= 0 and int(b.buildings[bi].owner) == 1:
					t = t.to_lower()
				elif bi >= 0 and int(b.buildings[bi].owner) == -1:
					mark = "'"
				row += t + mark
		print("  ", row)
