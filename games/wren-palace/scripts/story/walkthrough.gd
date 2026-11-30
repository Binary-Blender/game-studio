extends RefCounted
## One way through the 0.1 slice, as the actions clicks make (scripts/story/world.gd).
## Demo runs play the first N of them (--demo-steps=N) to show any point in the story;
## tests/test_main.gd plays them all through the play screen and checks the end comes.

const STEPS := [
	{"do": "verb", "verb": "read", "id": "nurse_letter"},
	{"do": "go", "dir": "north"},                              # 2: the hall, Quill
	{"do": "verb", "verb": "touch", "id": "clock"},            # 3: learn to dive
	{"do": "go", "dir": "north"},                              # 4: the conservatory
	{"do": "use", "item": "lamp", "id": "moths"},
	{"do": "verb", "verb": "take", "id": "musicbox"},
	{"do": "shift", "layer": "then"},                          # 7: the summer evening
	{"do": "verb", "verb": "listen", "id": "radio"},
	{"do": "go", "dir": "south"},
	{"do": "go", "dir": "west"},                               # 10: the birthday tea
	{"do": "verb", "verb": "take", "id": "photo"},
	{"do": "shift", "layer": "now"},
	{"do": "use", "item": "photo", "id": "frame"},             # 13: reclaimed
	{"do": "use", "item": "musicbox", "id": "piano"},          # 14: reclaimed
	{"do": "go", "dir": "east"},
	{"do": "shift", "layer": "then"},
	{"do": "go", "dir": "up"},                                 # 17: the landing
	{"do": "go", "dir": "west"},
	{"do": "verb", "verb": "read", "id": "ledger"},            # 19: the ledger
	{"do": "travel", "room": "hall"},
	{"do": "go", "dir": "east"},                               # 21: the winter kitchen
	{"do": "verb", "verb": "take", "id": "key"},
	{"do": "travel", "room": "landing"},
	{"do": "shift", "layer": "now"},
	{"do": "go", "dir": "east"},                               # 25: the study
	{"do": "use", "item": "key", "id": "desk"},
	{"do": "verb", "verb": "read", "id": "letter"},            # 27: the end of part one
]
