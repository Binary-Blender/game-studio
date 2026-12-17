extends RefCounted
## Emberfall Miniatures — Standalone Data Catalog!
## 4 Warbands, 28 Miniature Kits (6 roles, 10 special rules), 5 Tactical Scenarios,
## 5 Calibrated Rival Generals, and the 3-Round Saturday Store Cup Tournament.

const SKILL_NOVICE := 0
const SKILL_CASUAL := 1
const SKILL_CLUB := 2
const SKILL_MASTER := 3

const SKILL_LABELS := {
	SKILL_NOVICE: "Novice",
	SKILL_CASUAL: "Casual",
	SKILL_CLUB: "Club Regular",
	SKILL_MASTER: "Town Master",
}

const SKILL_STARS := {
	SKILL_NOVICE: "★☆☆☆",
	SKILL_CASUAL: "★★☆☆",
	SKILL_CLUB: "★★★☆",
	SKILL_MASTER: "★★★★",
}

const SKILL_COLORS := {
	SKILL_NOVICE: Color(0.46, 0.72, 0.50),
	SKILL_CASUAL: Color(0.34, 0.62, 0.80),
	SKILL_CLUB: Color(0.86, 0.56, 0.22),
	SKILL_MASTER: Color(0.78, 0.26, 0.34),
}

const GENERALS := [
	{"id": "toby", "name": "Toby Cho", "first": "Toby", "skill": SKILL_NOVICE, "title": "Enthusiastic Tinker", "color": Color(0.84, 0.34, 0.28)},
	{"id": "lou", "name": "Lou Varga", "first": "Lou", "skill": SKILL_CASUAL, "title": "Parlor Regular", "color": Color(0.30, 0.56, 0.76)},
	{"id": "dale", "name": "Dale Pruitt", "first": "Dale", "skill": SKILL_CLUB, "title": "Siege Tactician", "color": Color(0.76, 0.50, 0.20)},
	{"id": "marge", "name": "Marge Okafor", "first": "Marge", "skill": SKILL_MASTER, "title": "Store Cup Champion", "color": Color(0.24, 0.56, 0.36)},
	{"id": "priya", "name": "Priya Nair", "first": "Priya", "skill": SKILL_MASTER, "title": "Tabletop Grandmaster", "color": Color(0.56, 0.32, 0.72)},
]

const POINTS_LIMIT := 100
const MIN_UNITS := 3
const MAX_UNITS := 7
const MAX_SAME := 2

const FACTIONS := [
	{
		"id": "boiler",
		"name": "The Boiler Guard",
		"color": Color(0.80, 0.50, 0.16),
		"accent": Color(0.98, 0.78, 0.34),
		"blurb": "Stout soldiers in steam plate. Slow, stubbornly armoured, and backed by black-powder firepower.",
	},
	{
		"id": "thorn",
		"name": "The Thornwild",
		"color": Color(0.28, 0.62, 0.34),
		"accent": Color(0.68, 0.90, 0.44),
		"blurb": "Woodland spirits, bowmen, and stag cavalry. Blistering speed through woods and savage charges.",
	},
	{
		"id": "tide",
		"name": "The Gravetide",
		"color": Color(0.24, 0.64, 0.62),
		"accent": Color(0.56, 0.94, 0.88),
		"blurb": "The drowned dead of Saltmarsh. Relentless numbers raised back to battle by their Tide Caller.",
	},
	{
		"id": "tinker",
		"name": "The Tinker Guild",
		"color": Color(0.60, 0.34, 0.76),
		"accent": Color(0.92, 0.62, 0.98),
		"blurb": "Goblin steam-engineers. Wild volley fire, clockwork walkers, and one whistling Kettle Cannon.",
	},
]

const KEY_TEXT := {
	"bulwark": "Bulwark: allies within 2 squares improve Save by +1.",
	"swift": "Swift: Pine Woods cost only 1 movement instead of 2.",
	"charge": "Charge: +1 melee attack per model when moving into combat.",
	"rend": "Rend: enemy Armour Save is 1 worse in melee.",
	"raise": "Raise: start of round, heal a wounded ally within 3 squares for 2W.",
	"mend": "Mend: regenerates 1 wound at the start of every round.",
	"rally": "Rally: allies within 2 squares hit 1 better in melee.",
	"tinker": "Tinker: allies within 2 squares fire +1 extra shot.",
	"snipe": "Snipe: shooting ignores Woods and Ruins cover bonuses!",
	"blast": "Blast: +2 extra dice against enemy squads of 4+ models!",
}

const UNITS := [
	# --- THE BOILER GUARD (7 kits) ---
	{"id": "bg-marshal", "name": "Forge Marshal", "faction": "boiler", "role": "leader", "models": 1, "w": 4, "move": 3, "a": 4, "hit": 3, "shots": 0, "range": 0, "shoot": 0, "save": 3, "dmg": 1, "keys": ["bulwark"], "points": 18, "blurb": "Carries the furnace on his back and the shield line on his shoulders."},
	{"id": "bg-shieldwall", "name": "Shieldwall", "faction": "boiler", "role": "troops", "models": 5, "w": 1, "move": 3, "a": 1, "hit": 4, "shots": 0, "range": 0, "shoot": 0, "save": 4, "dmg": 1, "keys": [], "points": 14, "blurb": "Five iron tower shields locked edge to edge."},
	{"id": "bg-sappers", "name": "Sapper Pioneers", "faction": "boiler", "role": "troops", "models": 4, "w": 1, "move": 3, "a": 1, "hit": 4, "shots": 1, "range": 3, "shoot": 4, "save": 5, "dmg": 1, "keys": ["blast"], "points": 15, "blurb": "Short-range soot-bombs built to scatter dense infantry."},
	{"id": "bg-gunners", "name": "Rivet Gunners", "faction": "boiler", "role": "ranged", "models": 4, "w": 1, "move": 3, "a": 1, "hit": 5, "shots": 1, "range": 5, "shoot": 4, "save": 5, "dmg": 1, "keys": [], "points": 15, "blurb": "Red-hot iron rivets fired in deafening volleys."},
	{"id": "bg-knights", "name": "Steam Knights", "faction": "boiler", "role": "elite", "models": 3, "w": 2, "move": 3, "a": 2, "hit": 3, "shots": 0, "range": 0, "shoot": 0, "save": 3, "dmg": 1, "keys": ["rend"], "points": 22, "blurb": "Piston-driven maces that treat enemy plate as a suggestion."},
	{"id": "bg-drakes", "name": "Furnace Guard", "faction": "boiler", "role": "elite", "models": 3, "w": 2, "move": 3, "a": 2, "hit": 3, "shots": 1, "range": 3, "shoot": 4, "save": 3, "dmg": 1, "keys": ["bulwark"], "points": 24, "blurb": "Brazier-halberdiers who anchor objectives like granite."},
	{"id": "bg-engine", "name": "Old Bellows", "faction": "boiler", "role": "monster", "models": 1, "w": 7, "move": 2, "a": 3, "hit": 4, "shots": 2, "range": 7, "shoot": 4, "save": 3, "dmg": 2, "keys": ["blast"], "points": 30, "blurb": "A brass siege-walker with a name and a terrible temper."},

	# --- THE THORNWILD (7 kits) ---
	{"id": "tw-seer", "name": "Antler Seer", "faction": "thorn", "role": "leader", "models": 1, "w": 3, "move": 4, "a": 3, "hit": 3, "shots": 2, "range": 4, "shoot": 3, "save": 5, "dmg": 1, "keys": ["rally", "swift"], "points": 18, "blurb": "Reads the canopy wind. The wind always says: strike now."},
	{"id": "tw-runners", "name": "Briar Runners", "faction": "thorn", "role": "troops", "models": 6, "w": 1, "move": 5, "a": 1, "hit": 4, "shots": 0, "range": 0, "shoot": 0, "save": 6, "dmg": 1, "keys": ["swift"], "points": 11, "blurb": "Through the timber before the foe finishes raising a shield."},
	{"id": "tw-archers", "name": "Hollow Archers", "faction": "thorn", "role": "ranged", "models": 5, "w": 1, "move": 4, "a": 1, "hit": 5, "shots": 1, "range": 6, "shoot": 3, "save": 6, "dmg": 1, "keys": ["swift"], "points": 15, "blurb": "Five yew longbows with razor-clean sight lines."},
	{"id": "tw-stalkers", "name": "Canopy Stalkers", "faction": "thorn", "role": "ranged", "models": 3, "w": 1, "move": 5, "a": 1, "hit": 4, "shots": 1, "range": 7, "shoot": 3, "save": 5, "dmg": 1, "keys": ["swift", "snipe"], "points": 17, "blurb": "Thorn-dart sharpshooters who pick targets straight through cover."},
	{"id": "tw-riders", "name": "Stag Riders", "faction": "thorn", "role": "elite", "models": 3, "w": 2, "move": 6, "a": 2, "hit": 3, "shots": 0, "range": 0, "shoot": 0, "save": 4, "dmg": 1, "keys": ["charge", "swift"], "points": 22, "blurb": "Antlers lowered, ash spears levelled at a thunderous gallop."},
	{"id": "tw-bears", "name": "Bramble Bears", "faction": "thorn", "role": "elite", "models": 2, "w": 3, "move": 4, "a": 3, "hit": 3, "shots": 0, "range": 0, "shoot": 0, "save": 4, "dmg": 1, "keys": ["charge", "mend"], "points": 24, "blurb": "Moss-backed titans that shrug off volleys and crash lines."},
	{"id": "tw-oakfather", "name": "The Oakfather", "faction": "thorn", "role": "monster", "models": 1, "w": 9, "move": 3, "a": 5, "hit": 4, "shots": 0, "range": 0, "shoot": 0, "save": 4, "dmg": 2, "keys": ["swift", "mend"], "points": 30, "blurb": "Older than Willow Lane. Doesn't care for trespassers."},

	# --- THE GRAVETIDE (7 kits) ---
	{"id": "gt-caller", "name": "Tide Caller", "faction": "tide", "role": "leader", "models": 1, "w": 3, "move": 3, "a": 2, "hit": 4, "shots": 2, "range": 5, "shoot": 4, "save": 5, "dmg": 1, "keys": ["raise"], "points": 18, "blurb": "What the tide claimed, his brass bell calls back."},
	{"id": "gt-legion", "name": "Drowned Legion", "faction": "tide", "role": "troops", "models": 7, "w": 1, "move": 3, "a": 1, "hit": 5, "shots": 0, "range": 0, "shoot": 0, "save": 6, "dmg": 1, "keys": [], "points": 11, "blurb": "Seven barnacle-clad sailors. There are always more."},
	{"id": "gt-slingers", "name": "Bone Slingers", "faction": "tide", "role": "ranged", "models": 5, "w": 1, "move": 3, "a": 1, "hit": 5, "shots": 1, "range": 5, "shoot": 5, "save": 6, "dmg": 1, "keys": [], "points": 11, "blurb": "They throw what they have plenty of."},
	{"id": "gt-harpoon", "name": "Reef Harpooners", "faction": "tide", "role": "ranged", "models": 3, "w": 1, "move": 3, "a": 1, "hit": 4, "shots": 1, "range": 6, "shoot": 4, "save": 5, "dmg": 2, "keys": ["snipe"], "points": 18, "blurb": "Heavy iron harpoons that skewer elites behind ruins."},
	{"id": "gt-knights", "name": "Grave Knights", "faction": "tide", "role": "elite", "models": 3, "w": 2, "move": 4, "a": 2, "hit": 3, "shots": 0, "range": 0, "shoot": 0, "save": 4, "dmg": 1, "keys": ["charge"], "points": 21, "blurb": "Verdigris plate and kelp banners at a dead gallop."},
	{"id": "gt-wraiths", "name": "Abyssal Wraiths", "faction": "tide", "role": "elite", "models": 3, "w": 2, "move": 5, "a": 2, "hit": 3, "shots": 0, "range": 0, "shoot": 0, "save": 4, "dmg": 1, "keys": ["swift", "rend"], "points": 23, "blurb": "Drifting lantern-ghosts whose blades chill right through armour."},
	{"id": "gt-hulk", "name": "Barrow Hulk", "faction": "tide", "role": "monster", "models": 1, "w": 9, "move": 3, "a": 4, "hit": 4, "shots": 0, "range": 0, "shoot": 0, "save": 5, "dmg": 2, "keys": ["mend"], "points": 28, "blurb": "Half shipwreck, half colossus. Swings the anchor."},

	# --- THE TINKER GUILD (7 kits) ---
	{"id": "tg-nix", "name": "Chief Tinker Nix", "faction": "tinker", "role": "leader", "models": 1, "w": 3, "move": 4, "a": 2, "hit": 4, "shots": 3, "range": 5, "shoot": 4, "save": 5, "dmg": 1, "keys": ["tinker"], "points": 18, "blurb": "Has a wrench for every problem and a problem for every wrench."},
	{"id": "tg-gang", "name": "Wrench Gang", "faction": "tinker", "role": "troops", "models": 7, "w": 1, "move": 4, "a": 1, "hit": 4, "shots": 0, "range": 0, "shoot": 0, "save": 6, "dmg": 1, "keys": [], "points": 11, "blurb": "Seven goblins and a toolbox. Something's getting dismantled."},
	{"id": "tg-sparklocks", "name": "Sparklock Crew", "faction": "tinker", "role": "ranged", "models": 4, "w": 1, "move": 4, "a": 1, "hit": 5, "shots": 2, "range": 5, "shoot": 4, "save": 6, "dmg": 1, "keys": [], "points": 14, "blurb": "Homemade lightning coils. Aim is a work in progress."},
	{"id": "tg-gyros", "name": "Gyro-Bombers", "faction": "tinker", "role": "ranged", "models": 3, "w": 1, "move": 6, "a": 1, "hit": 5, "shots": 1, "range": 4, "shoot": 4, "save": 5, "dmg": 1, "keys": ["swift", "blast"], "points": 18, "blurb": "Clockwork copters dropping whistling soot-kegs from above."},
	{"id": "tg-stalkers", "name": "Clockwork Stalkers", "faction": "tinker", "role": "elite", "models": 3, "w": 2, "move": 5, "a": 2, "hit": 3, "shots": 0, "range": 0, "shoot": 0, "save": 4, "dmg": 1, "keys": ["rend"], "points": 21, "blurb": "Brass stilts, buzz-scythes, and a pilot who can't see over the dash."},
	{"id": "tg-ogre", "name": "Cog-Ogre Brawler", "faction": "tinker", "role": "elite", "models": 2, "w": 3, "move": 4, "a": 3, "hit": 4, "shots": 0, "range": 0, "shoot": 0, "save": 3, "dmg": 1, "keys": ["bulwark", "charge"], "points": 24, "blurb": "Boiler-armoured bruisers bolted together on Tuesday night."},
	{"id": "tg-cannon", "name": "The Kettle Cannon", "faction": "tinker", "role": "monster", "models": 1, "w": 6, "move": 2, "a": 2, "hit": 5, "shots": 4, "range": 8, "shoot": 4, "save": 4, "dmg": 2, "keys": ["blast"], "points": 29, "blurb": "It whistles loud right before everything goes sideways."},
]

const SCENARIOS := [
	{
		"id": "shardfall",
		"name": "Shardfall Basin",
		"rounds": 5,
		"shard_vp": 1,
		"leader_bounty": 2,
		"blurb": "Classic 3-Shard Domination! Hold uncontested Ember Shards at the end of each round (+1 VP) & claim unit kills.",
		"half": [
			"........",
			"...w...o",
			"..ww.r..",
			"...u....",
			"....w..o",
			"...u....",
			"..ww.r..",
			"...w...o",
			"........",
		],
	},
	{
		"id": "broken_bridge",
		"name": "The Broken Causeway",
		"rounds": 5,
		"shard_vp": 1,
		"leader_bounty": 2,
		"blurb": "Twin rocky narrows funnel both warbands across ruined stone fortifications toward 3 central shards.",
		"half": [
			".....r..",
			"..u..r.o",
			"....w...",
			"..w...u.",
			".......o",
			"..w...u.",
			"....w...",
			"..u..r.o",
			".....r..",
		],
	},
	{
		"id": "ember_spire",
		"name": "King of the Ember Spire",
		"rounds": 5,
		"shard_vp": 3,
		"leader_bounty": 2,
		"blurb": "One colossal Central Crystal Spire worth +3 VP per round! Control the ruined courtyard at all costs!",
		"half": [
			"........",
			"..w..u..",
			"..w.r...",
			".....u..",
			".......o",
			".....u..",
			"..w.r...",
			"..w..u..",
			"........",
		],
	},
	{
		"id": "headhunter",
		"name": "Warlord Assassination",
		"rounds": 5,
		"shard_vp": 1,
		"leader_bounty": 5,
		"blurb": "2 flank shards—and a massive +5 VP bounty for cutting down the enemy Warlord!",
		"half": [
			"........",
			"...u.w..",
			"..r....o",
			"....w...",
			"...r.u..",
			"....w...",
			"..r....o",
			"...u.w..",
			"........",
		],
	},
	{
		"id": "sandbox",
		"name": "Custom 3D Tabletop",
		"rounds": 5,
		"shard_vp": 1,
		"leader_bounty": 2,
		"blurb": "Open battle mat! Place your own 3D Woods, Crag Rocks, Stone Ruins & Ember Shards before rolling initiative!",
		"half": [
			"........",
			".......o",
			"........",
			"........",
			".......o",
			"........",
			"........",
			".......o",
			"........",
		],
	},
]

const TOURNAMENT_ROUNDS := [
	{
		"round": 1,
		"stage": "Quarterfinal — Table 3",
		"npc_id": "toby",
		"faction": "tinker",
		"skill": SKILL_NOVICE,
		"scenario": "shardfall",
		"list": ["tg-nix", "tg-gang", "tg-gang", "tg-sparklocks", "tg-gyros", "tg-stalkers"],
	},
	{
		"round": 2,
		"stage": "Semifinal — Table 2",
		"npc_id": "dale",
		"faction": "boiler",
		"skill": SKILL_CLUB,
		"scenario": "broken_bridge",
		"list": ["bg-marshal", "bg-shieldwall", "bg-gunners", "bg-knights", "bg-engine"],
	},
	{
		"round": 3,
		"stage": "Championship Final — Centerpiece Table!",
		"npc_id": "marge",
		"faction": "thorn",
		"skill": SKILL_MASTER,
		"scenario": "ember_spire",
		"list": ["tw-seer", "tw-runners", "tw-stalkers", "tw-riders", "tw-oakfather"],
	},
]

static var _unit_by_id: Dictionary = {}


static func get_general(gid: String) -> Dictionary:
	for g in GENERALS:
		if str(g["id"]) == gid:
			return g
	return GENERALS[0]


static func skill_label(sk: int) -> String:
	return str(SKILL_LABELS.get(sk, "Casual"))


static func skill_stars(sk: int) -> String:
	return str(SKILL_STARS.get(sk, "★★☆☆"))


static func skill_color(sk: int) -> Color:
	return SKILL_COLORS.get(sk, Color(0.4, 0.6, 0.8)) as Color


static func get_faction(fid: String) -> Dictionary:
	for f in FACTIONS:
		if str(f["id"]) == fid:
			return f
	return FACTIONS[0]


static func get_unit(uid: String) -> Dictionary:
	if _unit_by_id.is_empty():
		for u in UNITS:
			_unit_by_id[str(u["id"])] = u
	return _unit_by_id.get(uid, {}) as Dictionary


static func units_for_faction(fid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u in UNITS:
		if str(u["faction"]) == fid:
			out.append(u)
	return out


static func get_scenario(sid: String) -> Dictionary:
	for sc in SCENARIOS:
		if str(sc["id"]) == sid:
			return sc
	return SCENARIOS[0]


static func points_of(list: Array) -> int:
	var sum := 0
	for id_v in list:
		var u := get_unit(str(id_v))
		sum += int(u.get("points", 0))
	return sum


static func validate_army(list: Array) -> Array[String]:
	var errs: Array[String] = []
	if list.is_empty():
		return ["Pick a Leader and at least 2 more units!"]
	var factions := {}
	var leaders := 0
	var monsters := 0
	var counts := {}
	for id_v in list:
		var uid := str(id_v)
		var u := get_unit(uid)
		if u.is_empty():
			return ["Unknown unit: " + uid]
		factions[str(u["faction"])] = true
		if str(u["role"]) == "leader":
			leaders += 1
		if str(u["role"]) == "monster":
			monsters += 1
		counts[uid] = int(counts.get(uid, 0)) + 1
	if factions.size() > 1:
		errs.append("Army must belong to a single warband.")
	if leaders != 1:
		errs.append("Needs exactly 1 Leader." if leaders == 0 else "Only 1 Leader allowed.")
	if monsters > 1:
		errs.append("At most 1 Monster or War Machine.")
	if list.size() < MIN_UNITS:
		errs.append("Needs at least %d units." % MIN_UNITS)
	if list.size() > MAX_UNITS:
		errs.append("At most %d units allowed." % MAX_UNITS)
	for uid in counts.keys():
		if int(counts[uid]) > MAX_SAME:
			errs.append("%s: at most %d copies." % [str(get_unit(str(uid))["name"]), MAX_SAME])
	var pts := points_of(list)
	if pts > POINTS_LIMIT:
		errs.append("%d / %d pts — over limit!" % [pts, POINTS_LIMIT])
	return errs


static func preset_army(fid: String, style: String = "balanced") -> Array[String]:
	match fid:
		"boiler":
			if style == "heavy":
				return ["bg-marshal", "bg-shieldwall", "bg-knights", "bg-drakes", "bg-sappers"]
			return ["bg-marshal", "bg-shieldwall", "bg-gunners", "bg-knights", "bg-engine"]
		"thorn":
			if style == "heavy":
				return ["tw-seer", "tw-runners", "tw-riders", "tw-bears", "tw-stalkers"]
			return ["tw-seer", "tw-runners", "tw-stalkers", "tw-riders", "tw-oakfather"]
		"tide":
			if style == "heavy":
				return ["gt-caller", "gt-legion", "gt-harpoon", "gt-knights", "gt-wraiths"]
			return ["gt-caller", "gt-legion", "gt-harpoon", "gt-knights", "gt-hulk"]
		_:
			if style == "heavy":
				return ["tg-nix", "tg-gang", "tg-gyros", "tg-stalkers", "tg-ogre"]
			return ["tg-nix", "tg-gang", "tg-sparklocks", "tg-gyros", "tg-cannon"]
