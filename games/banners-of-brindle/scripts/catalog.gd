extends RefCounted
## Banners of Brindle — Noble Houses & Kettle Creek Rival Roster (2 to 4 players).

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

const HOUSES := [
	{"id": "brindle", "name": "House Brindle", "short": "You", "color": Color(0.16, 0.56, 0.48), "tint": Color(0.84, 0.94, 0.90)},
	{"id": "redcliff", "name": "House Redcliff", "short": "Redcliff", "color": Color(0.78, 0.24, 0.24), "tint": Color(0.96, 0.86, 0.85)},
	{"id": "marigold", "name": "House Marigold", "short": "Marigold", "color": Color(0.84, 0.58, 0.12), "tint": Color(0.98, 0.93, 0.80)},
	{"id": "dunmere", "name": "House Dunmere", "short": "Dunmere", "color": Color(0.50, 0.28, 0.72), "tint": Color(0.92, 0.87, 0.96)},
]

const RIVALS := [
	{"id": "nadia", "name": "Nadia Haddad", "first": "Nadia", "skill": SKILL_NOVICE},
	{"id": "toby", "name": "Toby Cho", "first": "Toby", "skill": SKILL_CASUAL},
	{"id": "ruth", "name": "Ruth Halvorsen", "first": "Ruth", "skill": SKILL_CASUAL},
	{"id": "dale", "name": "Dale Pruitt", "first": "Dale", "skill": SKILL_CLUB},
	{"id": "marge", "name": "Marge Okafor", "first": "Marge", "skill": SKILL_CLUB},
	{"id": "lou", "name": "Lou Varga", "first": "Lou", "skill": SKILL_MASTER},
	{"id": "priya", "name": "Priya Nair", "first": "Priya", "skill": SKILL_MASTER},
]


static func get_house(seat: int) -> Dictionary:
	return HOUSES[clampi(seat, 0, HOUSES.size() - 1)]


static func get_rival(rid: String) -> Dictionary:
	for r in RIVALS:
		if str(r["id"]) == rid:
			return r
	return RIVALS[0]


static func skill_label(sk: int) -> String:
	return str(SKILL_LABELS.get(sk, "Casual"))


static func skill_stars(sk: int) -> String:
	return str(SKILL_STARS.get(sk, "★★☆☆"))


static func skill_color(sk: int) -> Color:
	return SKILL_COLORS.get(sk, Color(0.4, 0.6, 0.8)) as Color
