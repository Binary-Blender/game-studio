"""Writes act one's mission maps (data/maps/m01.json .. m05.json) from the grids below.

Run from anywhere:  python3 data/maps/src/make_missions.py   (plain Python 3, no packages)

Each mission is four grids of the same size, rows top (y = 0) to bottom:
- tiles:   rules.json terrain, one character a cell (. open, = road, : rubble, # ruins,
           ~ water, b bridge, H headquarters, F factory, Y salvage yard)
- heights: 0-3 a cell; a step of more than one level is a cliff
- marks:   who stands where and who owns what. A unit letter, upper case for you (side 0)
           and lower case for Grist (side 1): C commander, S scavenger, O scout, B brawler,
           A artillery, L lancer, Y flyer, M mender, W siege walker. On a building cell,
           0 or 1 is its owner (anything else: neutral); a unit standing on a building
           leaves it neutral unless the cell is in `owners`.
It also prints an ASCII view of each map (tiles with units, and heights) and checks that
every side's ground units can reach the other side's headquarters.
"""

import json
import os
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
MAPS = os.path.normpath(os.path.join(HERE, ".."))
RULES = os.path.normpath(os.path.join(HERE, "..", "..", "rules.json"))

UNIT_LETTERS = {"c": "commander", "s": "scavenger", "o": "scout", "b": "brawler", "a": "artillery",
                "l": "lancer", "y": "flyer", "m": "mender", "w": "siege"}
ACT_ONE = ["scavenger", "scout", "brawler", "artillery", "lancer", "mender", "flyer", "siege"]

MISSIONS = [
    {
        "id": "m01",
        "name": "Salvage Rights",
        "comment": "Salvage Rights (act one, mission 1): a small flat yard country with one low mound in the middle. Vell's crew starts bottom-left with a factory; Grist's scouts hold a camp top-right with no factory, so every raider lost is gone for good. Learn to move, capture and fight.",
        "buildable": ["scavenger", "scout"],
        "starting_scrap": [20, 0],
        "tiles": [
            "#...:..Y=H",
            "..Y....==.",
            ".:....==:.",
            "....===...",
            "..==...#Y.",
            ".Y=..:....",
            "..=.==....",
            ".:==...:..",
            "F==..Y..#.",
            "H=...:..Y.",
        ],
        "heights": [
            "0000000000",
            "0000000000",
            "0000000000",
            "0000000000",
            "0000110000",
            "0000110000",
            "0000000000",
            "0000000000",
            "0000000000",
            "0000000000",
        ],
        "marks": [
            "..o....1.1",
            "......sco.",
            "........s.",
            "..........",
            "..........",
            "..........",
            "..........",
            "S...S.....",
            "0CO.......",
            "0.........",
        ],
    },
    {
        "id": "m02",
        "name": "The Kessel Crossing",
        "comment": "The Kessel Crossing (act one, mission 2): the river Kessel cuts the map in two. The road crosses on the west bridge, under the guns Grist has dug in on the hill opposite; the long way round is a rubble ford in the east, slow for wheels and treads. Vell's crew starts south, Grist's raiders hold the north bank with a factory.",
        "buildable": ["scavenger", "scout", "brawler", "artillery"],
        "starting_scrap": [60, 30],
        "tiles": [
            "..#..Y...:..",
            ".Y..=====.F.",
            "..:.=.##.=H.",
            "...==....=..",
            ".#.=..:..=Y.",
            "...=.....:..",
            "~~~b~~~~~:~~",
            "~~~b~~~~~:~~",
            ".:.=....:...",
            ".Y.=.#...Y..",
            "...==.....:.",
            ".F..=====.#.",
            ".H...:..=Y..",
            "..Y.....=...",
        ],
        "heights": [
            "000000000000",
            "000000000000",
            "000001100000",
            "000012210000",
            "000012210000",
            "000001100000",
            "000000000000",
            "000000000000",
            "000000000000",
            "000000000000",
            "000000110000",
            "000000000000",
            "000000000000",
            "000000000000",
        ],
        "marks": [
            "............",
            "........sc1.",
            "..........1.",
            "......a..s..",
            ".....a......",
            "...s........",
            "............",
            "............",
            "............",
            "............",
            "..S.B.......",
            ".0.S.O......",
            ".0C.........",
            "...A........",
        ],
    },
    {
        "id": "m03",
        "name": "Mira's Workshop",
        "comment": "Mira's Workshop (act one, mission 3): a walled town on a low rise in a field of ruins. Its walls are ruins a level above the streets, two above the ground outside: climb them from inside to fight from cover; from outside they are cliffs, and the only ways in are the north and east gates. Vell's crew holds the town and Mira's workshop (its factory); Grist's raiders ring it, with their factory and headquarters to the north-east and an empty factory east of the town for whoever breaks out first. Hold the gates, then break out.",
        "buildable": ["scavenger", "scout", "brawler", "artillery", "lancer", "mender"],
        "starting_scrap": [80, 0],
        "tiles": [
            "..#..:...Y..:.",
            ".#..Y..#..==H.",
            "...:....===F..",
            "#..#..===..#..",
            "..:..==..:..Y.",
            ".Y..=...#.....",
            ".###=###..#...",
            ".#.....#.:..F.",
            ".#.Y...#...:..",
            ".#..=..=====..",
            ".#.F.Y.#.#..Y.",
            ".#..H..#..:...",
            ".#######.#..#.",
            "......:....:..",
        ],
        "heights": [
            "00000000000000",
            "00000000000000",
            "00000000000000",
            "00000000000000",
            "00000000000000",
            "00000000000000",
            "02221222000000",
            "02111112000000",
            "02111112000000",
            "02111111000000",
            "02111112000000",
            "02111112000000",
            "02222222000000",
            "00000000000000",
        ],
        "marks": [
            "..............",
            "..........b.1c",
            ".........s.1..",
            "..............",
            "...s..b.......",
            "..........a...",
            "..............",
            "....LS........",
            "..M0..........",
            "..S..BB..b....",
            "...0.0........",
            "....0C........",
            "..............",
            "..............",
        ],
    },
    {
        "id": "m04",
        "name": "The Ridge Line",
        "comment": "The Ridge Line (act one, mission 4): two ridges cross the map, two levels high with cliff faces. Ground units climb them only at the ramps near the ends, or go through the narrow pass in each, under the guns on the heights; a level-3 crag crowns each ridge (Grist's gun is dug in on the northern one). Grist's flyers ignore all of it. Vell's crew starts south with two factories to his one.",
        "buildable": ACT_ONE,
        "starting_scrap": [60, 0],
        "tiles": [
            "#...Y.....:...",
            "..:...==H==.F.",
            ".Y......=...Y.",
            "..........:...",
            ".:..:##.=..#..",
            "...#....=.....",
            "........=.....",
            "Y...:=====..:Y",
            "..:..=...#....",
            ".#...=..:...#.",
            "..#..=...#....",
            "....:=........",
            ".Y...==....:Y.",
            "...F..=..F....",
            "..:...H...#...",
            ".Y.....:....Y.",
        ],
        "heights": [
            "00000000000000",
            "00000000000000",
            "00000000000000",
            "00010000000100",
            "22222332022222",
            "22222222022222",
            "01000000000010",
            "00000000000000",
            "00100000000100",
            "22222022222222",
            "22222022232222",
            "00010000001000",
            "00000000000000",
            "00000000000000",
            "00000000000000",
            "00000000000000",
        ],
        "marks": [
            "..............",
            "........1c..1.",
            "..s...y...y...",
            "........b...s.",
            "......a.......",
            "....l.........",
            "..............",
            "..............",
            "..............",
            "..............",
            "..............",
            "..............",
            "....LB.L......",
            "..S0..A..0....",
            "......0C......",
            "..............",
        ],
    },
    {
        "id": "m05",
        "name": "Grist's Yard",
        "comment": "Grist's Yard (act one, mission 5, the finale): Grist's fortified scrapyard fills the north-east, a level above the plain behind a moat and walls of ruins two levels high, with his headquarters on a raised keep. Three ways in: the west gate over a bridge, the south gate over a bridge, and a breach in the far corner over a rubble ford. Both sides have two factories; a low hill west of the moat looks over the walls. Vell's crew starts south-west.",
        "buildable": ACT_ONE,
        "starting_scrap": [120, 0],
        "tiles": [
            ".:..#..~#..:....",
            "..Y....~#.===H..",
            "....::.~#.F.=...",
            "..:.===b=====.Y.",
            "....=..~#..#....",
            ".Y..=..~#.Y..F..",
            "....=.:~#...=...",
            "Y...=..~####=##:",
            "....=..~~~~~b~~:",
            "..#.=#.....:=...",
            ".:..=Y#.:...=.Y.",
            ".F..=..#..Y.=...",
            "....=====:===...",
            "..H.=..Y....:#..",
            ".:...F....#...Y.",
            "......:.........",
        ],
        "heights": [
            "0000000021112221",
            "0000011021112221",
            "0000012021112221",
            "0000011011111111",
            "0000000021111111",
            "0000000021111111",
            "0000000021111111",
            "0000000022221221",
            "0000000000000000",
            "0000010000000000",
            "0000001000000000",
            "0000000000000000",
            "0000000000000000",
            "0000000000000000",
            "0000000000000000",
            "0000000000000000",
        ],
        "marks": [
            "................",
            ".........a...1c.",
            "..........1.....",
            "..........b...1.",
            "................",
            "........a....1..",
            "..........s.b.l.",
            "..........a.....",
            "................",
            "................",
            "................",
            ".0S.LB..........",
            "..AA.B..........",
            "..0COS..........",
            "...MM0..........",
            "................",
        ],
    },
]


def check_and_build(m, rules):
    tiles, heights, marks = m["tiles"], m["heights"], m["marks"]
    h, w = len(tiles), len(tiles[0])
    for grid, name in ((tiles, "tiles"), (heights, "heights"), (marks, "marks")):
        assert len(grid) == h and all(len(r) == w for r in grid), f"{m['id']}: {name} is {len(grid)} rows, widths {[len(r) for r in grid]}"
    terrain = rules["terrain"]
    for y in range(h):
        for x in range(w):
            assert tiles[y][x] in terrain, f"{m['id']}: unknown tile {tiles[y][x]!r} at {x},{y}"
            assert heights[y][x] in "0123", f"{m['id']}: bad height at {x},{y}"
    owners = m.get("owners", {})
    buildings, units = [], []
    for y in range(h):
        for x in range(w):
            t, mark = tiles[y][x], marks[y][x]
            if "building" in terrain[t]:
                owner = -1
                if mark in "01":
                    owner = int(mark)
                elif f"{x},{y}" in owners:
                    owner = owners[f"{x},{y}"]
                buildings.append({"cell": [x, y], "owner": owner})
            else:
                assert mark not in "01", f"{m['id']}: owner mark on a non-building at {x},{y}"
            if mark.lower() in UNIT_LETTERS:
                units.append({"type": UNIT_LETTERS[mark.lower()], "side": 0 if mark.isupper() else 1, "cell": [x, y]})
    units.sort(key=lambda u: (u["side"], u["type"] != "commander", u["cell"][1], u["cell"][0]))
    commanders = m.get("commanders", ["vell", "grist"])
    enemy = rules["commanders"][commanders[1]]["name"]
    data = {
        "_comment": m["comment"] + f" Format as Outpost's: tiles one character a cell (rules.json terrain); heights 0-3 a cell; buildings: owner 0 (you), 1 ({enemy}) or -1 (neutral); units start where listed; buildable: what the factories build here; starting_scrap: [you, {enemy}]. Made by data/maps/src/{m.get('made_by', 'make_missions.py')}.",
        "id": m["id"],
        "name": m["name"],
    }
    if "theme" in m:
        data["theme"] = m["theme"]
    data.update({
        "commanders": commanders,
        "buildable": m["buildable"],
        "starting_scrap": m["starting_scrap"],
        "tiles": tiles,
        "heights": heights,
        "buildings": buildings,
        "units": units,
    })
    return data


def reach(data, rules, move_class, start):
    """Cells a ground unit of this class can walk to from start (any number of turns)."""
    tiles, heights = data["tiles"], data["heights"]
    h, w = len(tiles), len(tiles[0])
    seen = {start}
    todo = deque([start])
    while todo:
        x, y = todo.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if not (0 <= nx < w and 0 <= ny < h) or (nx, ny) in seen:
                continue
            if rules["terrain"][tiles[ny][nx]]["cost"][move_class] <= 0:
                continue
            if abs(int(heights[ny][nx]) - int(heights[y][x])) > 1:
                continue
            seen.add((nx, ny))
            todo.append((nx, ny))
    return seen


def view(data):
    lines = []
    marks = {}
    for u in data["units"]:
        letter = [k for k, v in UNIT_LETTERS.items() if v == u["type"]][0]
        marks[tuple(u["cell"])] = letter.upper() if u["side"] == 0 else letter
    owner = {tuple(b["cell"]): b["owner"] for b in data["buildings"]}
    w = len(data["tiles"][0])
    lines.append("    " + "".join(str(x % 10) for x in range(w)) + "    " + "".join(str(x % 10) for x in range(w)))
    for y, row in enumerate(data["tiles"]):
        cells = ""
        for x, t in enumerate(row):
            if (x, y) in marks:
                cells += marks[(x, y)]
            elif (x, y) in owner and owner[(x, y)] >= 0:
                cells += t if owner[(x, y)] == 0 else t.lower()
            else:
                cells += t
        lines.append(f"{y:3} {cells}    {data['heights'][y]}")
    return "\n".join(lines)


def main(missions=MISSIONS):
    """Writes each mission's map after checking that every ground class can walk from your
    headquarters to the enemy's (and, with `reach_also`, to those cells too)."""
    with open(RULES, encoding="utf-8") as f:
        rules = json.load(f)
    for m in missions:
        data = check_and_build(m, rules)
        hqs = {b["owner"]: tuple(b["cell"]) for b in data["buildings"]
               if rules["terrain"][data["tiles"][b["cell"][1]][b["cell"][0]]].get("building") == "hq" and b["owner"] >= 0}
        for move_class in ("foot", "treads", "wheels"):
            seen = reach(data, rules, move_class, hqs[0])
            assert hqs[1] in seen, f"{m['id']}: {move_class} can't reach the enemy's headquarters"
            for cell in m.get("reach_also", []):
                assert tuple(cell) in seen, f"{m['id']}: {move_class} can't reach {cell}"
        path = os.path.join(MAPS, m["id"] + ".json")
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(data, f, indent=1)
            f.write("\n")
        print(f"{m['id']} {m['name']} ({len(data['tiles'][0])} x {len(data['tiles'])})")
        print("    (you: upper case; the enemy's buildings and units: lower case)")
        print(view(data))
        print()


if __name__ == "__main__":
    main()
